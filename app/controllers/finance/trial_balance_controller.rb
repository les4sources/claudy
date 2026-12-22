module Finance
  # La balance : report, débit, crédit et solde par compte sur une période.
  #
  # Le total débit doit égaler le total crédit. Cette égalité affichée en gros
  # est tout l'intérêt de la partie double : c'est la comptabilité qui se
  # contredit toute seule quand quelque chose cloche, au lieu d'attendre qu'un
  # humain remarque l'écart six mois plus tard.
  class TrialBalanceController < Finance::AccountingBaseController
    include Finance::BooksPeriod

    breadcrumb "Balance", :finance_trial_balance_path, match: :exact

    def index
      load_books_period
      @balance = Accounting::TrialBalance.new(entities: @entity || @entities.to_a, from: @from, to: @to)
      @rows = @balance.rows
    end

    def export
      load_books_period
      return redirect_unexportable(finance_trial_balance_path(books_params)) unless books_exportable?

      workbook = Accounting::BooksWorkbook.new(entity: @entity, from: @from, to: @to)
      send_workbook workbook.trial_balance, workbook.filename("balance")
    end
  end
end
