module Bookkeeping
  # Les comptages de caisse (epic #243) : la liste, et la grille de coupures.
  class CashCountProps < BaseProps
    def index
      {
        counts: CashCount.ordered.includes(:cash_account, :counted_by, :adjustment_cash_entry).map { |count| row(count) },
        urls: { sheet: view.finance_cash_sheet_path, new: view.new_finance_cash_count_path }
      }
    end

    # `counted_on` : la date dont on lit le solde théorique (celle du champ,
    # quand on la change). `expected_cents` est relu seul à chaque changement.
    def form(count, account:, counted_on:, expected_cents:)
      {
        account: account&.name,
        count: { counted_on: field(counted_on), comment: field(count.comment), resolution: field(count.resolution),
                 quantities: CashCount::DENOMINATIONS.map { |cents| [cents, count.quantity_for(cents)] }
                                                     .select { |_, quantity| quantity.positive? }
                                                     .map { |cents, quantity| { key: CashCount.denomination_key(cents), quantity: quantity.to_s } } },
        notes: denominations(CashCount::NOTES), coins: denominations(CashCount::COINS),
        expected_cents: expected_cents,
        expected_detail: (expected_detail(account, counted_on) if account),
        urls: { index: view.finance_cash_counts_path, save: count.persisted? ? view.finance_cash_count_path(count) : view.finance_cash_counts_path }
      }
    end

    private

    def denominations(units)
      units.map { |cents| { key: CashCount.denomination_key(cents), cents: cents, label: cents >= 100 ? "#{cents / 100} €" : "#{cents} c" } }
    end

    # Le solde théorique : le compte de la caisse au grand livre, ce jour-là.
    def expected_detail(account, date)
      detail("ecritures", comptes: account.general_account_id, structures: account.legal_entity_id, colonne: "solde", du: "exercice", au: date.iso8601)
    end

    def row(count)
      {
        id: count.id, date: long_date(count.counted_on), draft: count.draft?, counted_cents: count.counted_cents,
        expected_cents: count.expected_cents, expected_detail: expected_detail(count.cash_account, count.counted_on), difference_cents: count.difference_cents,
        resolution: count.resolution_label, comment: count.comment.presence, by: count.counted_by&.email,
        urls: { adjustment: (view.finance_cash_entry_path(count.adjustment_cash_entry) if count.adjustment_cash_entry),
                edit: (view.edit_finance_cash_count_path(count) if count.draft?) }
      }
    end
  end
end
