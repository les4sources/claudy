module Accounting
  # Les postes ouverts d'un côté (fournisseurs 44, clients 40) d'une structure
  # (Michael, 2026-12-22) : les lignes de tiers pas encore lettrées, lues sur la
  # même convention que les soldes (`Accounting::Balances`) — depuis l'à-nouveau
  # de l'exercice en cours quand il en a un, sinon tout l'historique.
  class OpenItems
    SIDES = ThirdPartyBalance::SIDES
    SIDES_FOR_SCREEN = { "suppliers" => "Fournisseurs (44)", "customers" => "Clients (40)" }.freeze

    Summary = Struct.new(:third_party, :count, :balance_cents, :due_sign, keyword_init: true) do
      def due_cents = balance_cents * due_sign
      def name = third_party&.name || "(sans tiers)"
    end

    attr_reader :legal_entity, :side

    def initialize(legal_entity:, side: "suppliers")
      @legal_entity = legal_entity
      @side = SIDES.key?(side) ? side : "suppliers"
    end

    def due_sign = side == "suppliers" ? -1 : 1
    def label = SIDES.dig(side, :label)

    def start_date
      fiscal_year = legal_entity.fiscal_year_for(Date.current)
      fiscal_year.starts_on if Balances.opening?(fiscal_year)
    end

    # Toutes les lignes de tiers du côté, lettrées ou non.
    def lines
      scope = JournalLine.joins(:journal_entry, :general_account)
                         .where(journal_entries: { legal_entity_id: legal_entity.id })
                         .where("general_accounts.code LIKE ?", "#{SIDES.dig(side, :prefix)}%")
      scope = scope.where("journal_entries.entry_date >= ?", start_date) if start_date
      scope
    end

    def open_lines = lines.where(lettering_id: nil)

    # Un résumé par tiers : ce qui reste ouvert, les lignes sans tiers d'abord,
    # puis les plus grosses dettes (ou créances).
    def summaries
      groups = open_lines.group(:third_party_id)
                         .pluck(:third_party_id, Arel.sql("COUNT(*)"), Arel.sql("SUM(journal_lines.debit_cents - journal_lines.credit_cents)"))
      parties = ThirdParty.unscoped.where(id: groups.map(&:first).compact).index_by(&:id)
      groups.map do |id, count, cents|
        Summary.new(third_party: parties[id], count: count, balance_cents: cents.to_i, due_sign: due_sign)
      end.sort_by { |s| [s.third_party ? 1 : 0, -s.due_cents.abs, s.name] }
    end
  end
end
