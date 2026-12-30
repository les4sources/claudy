module Accounting
  # Les montants reportés d'un exercice (demande de Gaëlle, 2026-12-30) : ce que
  # l'année d'avant a laissé sur les comptes de régularisation (490 à 493) et
  # les produits à recevoir (404), ligne par ligne, et ce qui en reste ouvert.
  #
  # L'à-nouveau n'en donne que le total par compte. On remonte donc aux
  # écritures de l'exercice précédent : une ligne et son contraire du même
  # montant s'annulent, le reste s'impute sur la plus ancienne. Si ce qu'on
  # retrouve ne fait pas le montant de l'à-nouveau (un bilan repris de Winbooks),
  # c'est la ligne de l'à-nouveau qui sert.
  #
  # Puis, pour chaque montant encore ouvert, `candidates` cherche dans l'exercice
  # le mouvement du MÊME montant, dans le sens qui le solde :
  #   * une ligne de trésorerie encore à affecter ;
  #   * une ligne déjà affectée, ou de facture d'achat, posée sur un autre
  #     compte : l'année la compte alors une seconde fois.
  #
  # Une charge ou un produit à reporter (490, 493) a été payé l'année d'avant :
  # aucun mouvement ne viendra, il s'extourne par une opération diverse.
  class CarriedItems
    # Préfixe de compte => ce qui le solde.
    SETTLED_BY = { "404" => :incoming, "490" => :reversal, "491" => :incoming, "492" => :outgoing, "493" => :reversal }.freeze
    CANDIDATE_SOURCES = %w[CashEntry PurchaseInvoice].freeze
    MAX_CANDIDATES = 10

    # `cents` : le montant reporté, signé (débit positif) ; `open_cents` : ce
    # qui en reste ; `settlements` : [[ligne, centimes]] de l'exercice.
    Item = Struct.new(:line, :cents, :open_cents, :settlements, keyword_init: true) do
      def open? = !open_cents.zero?
      def settled_cents = cents - open_cents
    end

    Account = Data.define(:general_account, :settled_by, :items) do
      def carried_cents = items.sum(&:cents)
      def open_cents = items.sum(&:open_cents)
      def open_items = items.select(&:open?)
      def settled_items = items.reject(&:open?)
    end

    Candidates = Data.define(:cash_entries, :journal_lines, :count)

    attr_reader :fiscal_year

    def self.settled_by(general_account) = SETTLED_BY[general_account.code.first(3)]

    # L'exercice à regarder d'abord : le plus ancien encore ouvert, celui qu'on
    # prépare à clôturer.
    def self.default_year(entity)
      years = entity.fiscal_years.sort_by(&:starts_on)
      years.reject(&:closed?).first || years.last
    end

    def initialize(fiscal_year:)
      @fiscal_year = fiscal_year
      @entity = fiscal_year.legal_entity
    end

    def accounts
      @accounts ||= general_accounts.filter_map do |general_account|
        items = items_of(general_account)
        next if items.empty?

        Account.new(general_account: general_account, settled_by: self.class.settled_by(general_account), items: items)
      end
    end

    def account(id) = accounts.find { |account| account.general_account.id == id.to_i }

    def candidates(account, item)
      return Candidates.new(cash_entries: [], journal_lines: [], count: 0) if account.settled_by == :reversal || !item.open?

      cash_entries = pending_cash_entries(item)
      journal_lines = misplaced_lines(item)
      kept = cash_entries.limit(MAX_CANDIDATES).to_a
      Candidates.new(cash_entries: kept, journal_lines: journal_lines.limit(MAX_CANDIDATES - kept.size).to_a,
                     count: cash_entries.count + journal_lines.count)
    end

    def pending_cash_entries(item)
      CashEntry.pending.where.missing(:cash_allocations).joins(:cash_account).includes(:cash_account)
               .where(cash_accounts: { legal_entity_id: @entity.id }, amount_cents: item.open_cents)
               .in_period(@fiscal_year.starts_on, @fiscal_year.ends_on).order(:entry_date, :id)
    end

    def misplaced_lines(item)
      column = item.open_cents.positive? ? :credit_cents : :debit_cents
      JournalLine.joins(:journal_entry, :general_account)
                 .preload(:general_account, :third_party, journal_entry: %i[fiscal_year source])
                 .where(column => item.open_cents.abs, journal_entries: { fiscal_year_id: @fiscal_year.id, source_type: CANDIDATE_SOURCES, reversal_of_id: nil })
                 .where.not(journal_entries: { id: reversed_entry_ids })
                 .where.not(general_account_id: excluded_account_ids)
                 .order("journal_entries.entry_date", :id)
    end

    private

    def general_accounts
      @general_accounts ||= GeneralAccount.with_deleted { GeneralAccount.ordered.where("LEFT(code, 3) IN (?)", SETTLED_BY.keys).to_a }
    end

    # Ni la trésorerie, ni les virements internes, ni un autre compte de report.
    def excluded_account_ids
      @excluded_account_ids ||= PostManualEntry.treasury_account_ids + general_accounts.map(&:id) +
                                GeneralAccount.where("code LIKE '58%'").pluck(:id)
    end

    def reversed_entry_ids = JournalEntry.where.not(reversal_of_id: nil).select(:reversal_of_id)

    # Les montants reportés d'un compte, avec ce que l'exercice en a soldé. Ses
    # propres régularisations (la taxe de séjour du 31 décembre) entrent dans le
    # calcul, pas dans la liste.
    def items_of(general_account)
      carried = carried_into(@fiscal_year, general_account)
      return [] if carried.empty?

      settle(carried + own_items(@fiscal_year, general_account))
      carried
    end

    def carried_into(year, general_account)
      return history(year, general_account) unless Balances.opening?(year)

      opening = to_items(lines(general_account).where(journal_entry_id: Balances.opening_entries(year).select(:id)))
      return [] if opening.empty?

      previous = previous_year(year)
      ending = previous ? ending_items(previous, general_account) : []
      ending.sum(&:cents) == opening.sum(&:cents) ? ending : opening
    end

    # Sans à-nouveau, le report est tout l'historique (convention de `Balances`),
    # plus l'ouverture passée en opération diverse au premier jour.
    def history(year, general_account)
      before = lines(general_account).where("journal_entries.entry_date < ?", year.starts_on)
      reissue(settle(to_items(without_reversals(before)) + to_items(first_day_lines(year, general_account))))
    end

    def ending_items(year, general_account)
      reissue(settle(carried_into(year, general_account) + own_items(year, general_account)))
    end

    # Les lignes de l'exercice lui-même, hors ouverture.
    def own_items(year, general_account)
      scope = without_reversals(lines(general_account).where(journal_entries: { fiscal_year_id: year.id }).where.not(journal_entries: { journal: "opening" }))
      scope = scope.where.not(id: first_day_lines(year, general_account)) unless Balances.opening?(year)
      to_items(scope)
    end

    def first_day_lines(year, general_account)
      without_reversals(lines(general_account).where(journal_entries: { fiscal_year_id: year.id, journal: "misc", entry_date: year.starts_on }))
        .where.not(journal_entries: { id: ManualEntry.where.not(extourne_of_id: nil).joins(:journal_entry).select("journal_entries.id") })
    end

    def lines(general_account)
      JournalLine.joins(:journal_entry).includes(:third_party, journal_entry: :fiscal_year)
                 .where(general_account_id: general_account.id, journal_entries: { legal_entity_id: @entity.id })
                 .order("journal_entries.entry_date", :id)
    end

    # Une écriture contre-passée et sa contre-passation s'annulent, si toutes
    # les deux sont du même côté de l'exercice.
    def without_reversals(scope)
      scope.to_a.then do |rows|
        entries = rows.map(&:journal_entry_id).to_set
        reversals = JournalEntry.where(reversal_of_id: entries.to_a, id: entries.to_a).pluck(:id, :reversal_of_id).flatten
        scope.where.not(journal_entry_id: reversals)
      end
    end

    def previous_year(year) = @entity.fiscal_years.find { |other| other.ends_on == year.starts_on - 1 }

    def to_items(scope)
      scope.map { |line| Item.new(line: line, cents: line.signed_cents, open_cents: line.signed_cents, settlements: []) }
    end

    # Ce qui reste d'une année devient le montant reporté de la suivante.
    def reissue(items)
      items.select(&:open?).map { |item| Item.new(line: item.line, cents: item.open_cents, open_cents: item.open_cents, settlements: []) }
    end

    # D'abord les contraires du même montant (le même tiers de préférence), puis
    # ce qui reste s'impute sur le plus ancien.
    def settle(items)
      items.each_with_index do |item, index|
        next unless item.open?

        opposites = items.drop(index + 1).select { |other| other.open_cents == -item.open_cents }
        pair = opposites.find { |other| other.line.third_party_id == item.line.third_party_id } || opposites.first
        impute(item, pair) if pair
      end
      items.each_with_index do |item, index|
        items.drop(index + 1).each do |other|
          break unless item.open?

          impute(item, other) if other.open? && other.open_cents.positive? != item.open_cents.positive?
        end
      end
      items
    end

    def impute(item, other)
      cents = [item.open_cents.abs, other.open_cents.abs].min * (item.open_cents <=> 0)
      item.open_cents -= cents
      other.open_cents += cents
      item.settlements << [other.line, cents]
      other.settlements << [item.line, -cents]
    end
  end
end
