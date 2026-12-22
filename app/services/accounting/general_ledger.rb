module Accounting
  # Le grand livre d'une ou plusieurs structures sur une période : compte par
  # compte, le report, chaque ligne avec le solde qui court, le solde final.
  # L'écran en lit un compte, l'export les lit tous.
  class GeneralLedger
    ANY = :any

    Section = Struct.new(:account, :opening_cents, :lines, keyword_init: true) do
      def debit_cents = lines.sum(&:debit_cents)
      def credit_cents = lines.sum(&:credit_cents)
      def closing_cents = opening_cents + debit_cents - credit_cents

      # Chaque ligne avec le solde du compte après elle.
      def running
        balance = opening_cents
        lines.map { |line| [line, balance += line.signed_cents] }
      end
    end

    # `third_party_id` : un tiers, `nil` pour les lignes sans tiers, `ANY` pour toutes.
    def initialize(entities:, from:, to:, account: nil, third_party_id: ANY)
      @entities = Array(entities)
      @from = from
      @to = to
      @account = account
      @third_party_id = third_party_id
    end

    # Les comptes qui ont un report ou un mouvement, dans l'ordre du plan.
    def sections
      @sections ||= begin
        ids = (openings.reject { |_, cents| cents.zero? }.keys + lines.keys).uniq
        accounts = GeneralAccount.with_deleted { GeneralAccount.where(id: ids).to_a }
        accounts.sort_by(&:code).map { |account| section(account) }
      end
    end

    def section(account)
      Section.new(account: account, opening_cents: openings[account.id], lines: lines.fetch(account.id, []))
    end

    private

    def by_third_party? = @third_party_id != ANY

    def openings
      @openings ||= @entities.each_with_object(Hash.new(0)) do |entity, sums|
        before = Balances.new(entity).before(@from, by_third_party: by_third_party?, only: @account&.id)
        before.each do |key, cents|
          account_id, third_party_id = key
          sums[account_id] += cents unless by_third_party? && third_party_id != @third_party_id
        end
      end
    end

    def lines
      @lines ||= begin
        scope = JournalLine.joins(:journal_entry)
                           .where(journal_entries: { entry_date: @from..@to, legal_entity_id: @entities.map(&:id) })
                           .includes(:team, :third_party, :lettering, journal_entry: %i[fiscal_year legal_entity])
                           .order("journal_entries.entry_date", "journal_entries.id", "journal_lines.id")
        scope = scope.where(general_account_id: @account.id) if @account
        scope = scope.where(third_party_id: @third_party_id) if by_third_party?
        scope.to_a.group_by(&:general_account_id)
      end
    end
  end
end
