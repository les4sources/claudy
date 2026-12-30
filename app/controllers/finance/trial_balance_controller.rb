module Finance
  # La balance : report, débit, crédit et solde par compte sur une période.
  #
  # Le total débit doit égaler le total crédit. Cette égalité affichée en gros
  # est tout l'intérêt de la partie double : c'est la comptabilité qui se
  # contredit toute seule quand quelque chose cloche, au lieu d'attendre qu'un
  # humain remarque l'écart six mois plus tard.
  #
  # Écran React (`app/frontend/pages/finance/trial_balance/index.tsx`).
  class TrialBalanceController < ::InertiaController
    include AccountingReactScreen
    open_to_entity_readers :index, :export
    include Finance::BooksPeriod

    def index
      load_books_period
      balance = Accounting::TrialBalance.new(entities: @entity || @entities.to_a, from: @from, to: @to)

      render inertia: {
        **books_props([["Exporter la balance", finance_export_trial_balance_path(books_params)]]),
        balanced: balance.balanced?,
        rows: balance.rows.map do |row|
          { id: row.account.id, code: row.account.code, name: row.account.name, url: finance_ledger_path(books_params(general_account_id: row.account.id)),
            detail: detail_url(comptes: row.account.id),
            opening_cents: row.opening_cents, debit_cents: row.debit_cents, credit_cents: row.credit_cents, closing_cents: row.closing_cents }
        end,
        totals: { opening_cents: balance.opening_cents, debit_cents: balance.debit_cents, credit_cents: balance.credit_cents,
                  closing_cents: balance.rows.sum(&:closing_cents) }
      }
    end

    def export
      load_books_period
      return redirect_unexportable(finance_trial_balance_path(books_params)) unless books_exportable?

      workbook = Accounting::BooksWorkbook.new(entity: @entity, from: @from, to: @to)
      send_workbook workbook.trial_balance, workbook.filename("balance")
    end

    private

    # L'écran y ajoute la colonne : report, débit, crédit ou solde.
    def detail_url(**filters) = amount_detail("ecritures", **filters, structures: @entity&.id, du: @from.iso8601, au: @to.iso8601)
  end
end
