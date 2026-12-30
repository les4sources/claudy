module Accounting
  # Ce qui sépare les comptes approuvés d'un exercice du grand livre de Claudy,
  # compte par compte. Zéro partout : le grand livre redonne les comptes
  # approuvés, et l'enregistrement ne sert plus qu'à le prouver.
  class ApprovedGap
    # Les trois montants sont signés du point de vue du compte (débit positif).
    Row = Data.define(:account, :approved_cents, :ledger_cents) do
      def gap_cents = approved_cents - ledger_cents
    end

    attr_reader :statement

    def initialize(statement)
      @statement = statement
      @fiscal_year = statement.fiscal_year
    end

    # Les charges et produits, puis le bilan : seulement les comptes qui
    # diffèrent. Sans bilan approuvé, rien à comparer.
    def income_rows = differing { |account| account.klass >= 6 }
    def balance_rows = @statement.balance_sheet? ? differing { |account| account.klass < 6 } : []

    # Un bénéfice en positif.
    def approved_result_cents = result(:approved_cents)
    def ledger_result_cents = result(:ledger_cents)
    def result_gap_cents = approved_result_cents - ledger_result_cents

    def ledger_cents(account) = ledger[account.id].to_i

    private

    def differing(&) = rows.select { |row| yield(row.account) && !row.gap_cents.zero? }
    def result(attribute) = -rows.select { |row| row.account.klass >= 6 }.sum(&attribute)

    def rows
      @rows ||= begin
        ids = @statement.sums.keys | ledger.keys
        accounts = GeneralAccount.with_deleted { GeneralAccount.where(id: ids).order(:code).to_a }
        accounts.reject(&:appropriation?).map { |account| Row.new(account, @statement.sums[account.id].to_i, ledger_cents(account)) }
      end
    end

    def ledger = @ledger ||= Balances.new(@fiscal_year.legal_entity).through(@fiscal_year.ends_on)
  end
end
