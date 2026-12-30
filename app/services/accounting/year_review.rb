module Accounting
  # La revue de l'année (Michael, 2026-12-30, demande de Gaëlle) : « je repasse
  # dans tous les comptes généraux et je regarde ce qui a été affecté ». Tout
  # l'exercice d'une structure, compte par compte, et devant, ce que personne
  # n'a encore affecté.
  #
  # Deux choses n'y sont pas, parce qu'il n'y a rien à y corriger : les comptes
  # de banque et de caisse (leurs lignes viennent des relevés), et les écritures
  # contre-passées dans l'exercice, qui s'annulent. Les soldes, eux, comptent
  # tout : ce sont ceux du grand livre et de la balance.
  class YearReview
    FAMILIES = { "charges" => [6], "produits" => [7], "bilan" => [1, 2, 3, 4, 5] }.freeze

    Row = Struct.new(:account, :line_ids, :closing_cents, :review, keyword_init: true) do
      def count = line_ids.size
      # Ce qui est arrivé sur le compte depuis qu'on l'a jugé bon.
      def fresh_ids = review ? line_ids - review.line_ids : []
      def done? = review.present? && fresh_ids.empty?
    end

    attr_reader :year, :query

    def initialize(year, query: nil)
      @year = year
      @entity = year.legal_entity
      @query = query.to_s.strip.presence
    end

    # Les comptes à relire, dans l'ordre du plan. Avec une recherche, ceux qui
    # ont une ligne trouvée, et ces lignes seulement.
    def rows
      @rows ||= begin
        ids = lines.group(:general_account_id).pluck(Arel.sql("journal_lines.general_account_id, ARRAY_AGG(journal_lines.id)")).to_h
        accounts = GeneralAccount.with_deleted { GeneralAccount.where(id: ids.keys).to_a }
        accounts.sort_by(&:code).map do |account|
          Row.new(account: account, line_ids: ids[account.id], closing_cents: closings[account.id], review: reviews[account.id])
        end
      end
    end

    # Les lignes d'un compte, dans l'ordre des dates.
    def lines_of(account)
      lines.where(general_account_id: account.id)
           .includes(:team, :third_party, journal_entry: :fiscal_year)
           .order("journal_entries.entry_date", "journal_entries.id", "journal_lines.id").to_a
    end

    # Combien de lignes du compte s'annulent deux à deux et ne se montrent pas.
    def cancelled_count(account)
      base.where(general_account_id: account.id, journal_entry_id: cancelled_entry_ids).count
    end

    # Les lignes de banque, de caisse et de Stripe encore à affecter.
    def pending
      scope = money.pending.includes(:cash_account, :cash_allocations).order(:entry_date, :id)
      query ? searched(scope) : scope
    end

    def excluded_count = money.where(status: "excluded").count

    # « Tout est bon » pour ce compte, au vu de `line_ids`. Une ligne arrivée
    # pendant la lecture n'y est pas : elle se signalera.
    def approve!(account, line_ids:, user:)
      seen = base.where(general_account_id: account.id, id: line_ids).pluck(:id)
      review = AccountReview.find_or_initialize_by(fiscal_year: year, general_account: account)
      review.update!(line_ids: seen, user: user)
      review
    end

    def reopen!(account) = AccountReview.where(fiscal_year: year, general_account: account).destroy_all

    private

    def money = CashEntry.in_period(year.starts_on, year.ends_on).where(cash_account_id: CashAccount.where(legal_entity_id: @entity.id).select(:id))

    def base
      JournalLine.joins(:journal_entry).where(journal_entries: { fiscal_year_id: year.id })
                 .where.not(general_account_id: PostManualEntry.treasury_account_ids)
    end

    def lines
      scope = base.where.not(journal_entry_id: cancelled_entry_ids)
      query ? scope.where(id: matching.select(:id)) : scope
    end

    # Une écriture et sa contre-passation, quand elles tombent dans la même
    # année : à cheval sur deux, chacune pèse sur la sienne et se relit.
    def cancelled_entry_ids
      @cancelled_entry_ids ||= begin
        entries = JournalEntry.where(fiscal_year_id: year.id)
        entries.where(reversal_of_id: entries.select(:id)).pluck(:id, :reversal_of_id).flatten
      end
    end

    # Le solde du grand livre au dernier jour, écritures annulées comprises.
    def closings = @closings ||= Balances.new(@entity).through(year.ends_on)
    def reviews = @reviews ||= AccountReview.where(fiscal_year: year).includes(:user).index_by(&:general_account_id)

    # Ce qu'on retient d'une ligne : un mot du libellé, un nom, un numéro de
    # compte ou d'écriture, un montant.
    def matching
      entries = JournalEntry.where(fiscal_year_id: year.id)
      parties = ThirdParty.where(text("third_parties.name")).select(:id)
      found = [
        JournalLine.where(text("journal_lines.label")),
        JournalLine.where(third_party_id: parties),
        JournalLine.where(general_account_id: GeneralAccount.where(text("general_accounts.name")).or(GeneralAccount.where("general_accounts.code LIKE ?", "#{like(query)}%")).select(:id)),
        JournalLine.where(journal_entry_id: entries.where(text("journal_entries.label")).select(:id)),
        JournalLine.where(journal_entry_id: entries.where(source_type: "CashEntry", source_id: CashEntry.matching(query).select(:id)).select(:id)),
        JournalLine.where(journal_entry_id: entries.where(source_type: "PurchaseInvoice", source_id: PurchaseInvoice.where(third_party_id: parties).select(:id)).select(:id))
      ]
      cents = CashEntry.searched_amount_cents(query)
      found << JournalLine.where(debit_cents: cents) << JournalLine.where(credit_cents: cents) if cents
      found.reduce(:or)
    end

    def searched(scope)
      cents = CashEntry.searched_amount_cents(query)
      cents ? scope.merge(CashEntry.matching(query).or(CashEntry.amount_between(cents, cents))) : scope.matching(query)
    end

    # Sans casse ni accents, comme la recherche du journal de trésorerie.
    def text(column)
      ["translate(lower(coalesce(#{column}, '')), ?, ?) LIKE ?", CashEntry::ACCENTS, CashEntry::SANS_ACCENTS, "%#{I18n.transliterate(like(query)).downcase}%"]
    end

    def like(value) = ActiveRecord::Base.sanitize_sql_like(value)
  end
end
