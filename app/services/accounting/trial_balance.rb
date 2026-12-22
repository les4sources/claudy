module Accounting
  # La balance générale : par compte, le report avant la période, les
  # mouvements au débit et au crédit, et le solde au dernier jour.
  #
  # Le report suit la convention de `Balances`, comme le grand livre : les deux
  # lectures donnent donc le même solde pour un même compte. L'à-nouveau est
  # une écriture du premier jour de l'exercice : il se lit dans les mouvements.
  class TrialBalance
    Row = Struct.new(:account, :opening_cents, :debit_cents, :credit_cents, keyword_init: true) do
      def movement_cents = debit_cents - credit_cents
      def closing_cents = opening_cents + movement_cents
    end

    def initialize(entities:, from:, to:)
      @entities = Array(entities)
      @from = from
      @to = to
    end

    def rows
      @rows ||= begin
        keys = (openings.keys + movements.keys).uniq
        accounts = GeneralAccount.with_deleted { GeneralAccount.where(id: keys).index_by(&:id) }
        keys.filter_map do |id|
          next unless accounts[id]

          debit, credit = movements.fetch(id, [0, 0])
          row = Row.new(account: accounts[id], opening_cents: openings[id], debit_cents: debit, credit_cents: credit)
          row unless [row.opening_cents, debit, credit].all?(&:zero?)
        end.sort_by { |row| row.account.code }
      end
    end

    def opening_cents = rows.sum(&:opening_cents)
    def debit_cents = rows.sum(&:debit_cents)
    def credit_cents = rows.sum(&:credit_cents)
    def balanced? = debit_cents == credit_cents

    private

    def openings
      @openings ||= @entities.each_with_object(Hash.new(0)) do |entity, sums|
        Balances.new(entity).before(@from).each { |id, cents| sums[id] += cents }
      end
    end

    def movements
      @movements ||= JournalLine.joins(:journal_entry)
                                .where(journal_entries: { entry_date: @from..@to, legal_entity_id: @entities.map(&:id) })
                                .group(:general_account_id)
                                .pluck(Arel.sql("general_account_id, SUM(debit_cents), SUM(credit_cents)"))
                                .to_h { |id, debit, credit| [id, [debit.to_i, credit.to_i]] }
    end
  end
end
