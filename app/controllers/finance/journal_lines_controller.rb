module Finance
  # Changer le compte d'une ligne depuis le grand livre (Michael, 2026-12-29).
  # Pas d'écran à soi : la fenêtre est dans `finance/ledger/index`, les règles
  # dans `Accounting::ChangeLineAccount`.
  class JournalLinesController < InertiaController
    include AccountingReactScreen

    def update
      line = JournalLine.find(params[:id])
      account = GeneralAccount.find_by(id: params[:general_account_id])
      Accounting::ChangeLineAccount.new(line: line, account: account, user: current_user).run!
      redirect_back_or_to finance_ledger_path, notice: "Ligne passée au #{account}."
    rescue Accounting::ChangeLineAccount::Refused => e
      redirect_back_or_to finance_ledger_path, inertia: { errors: { general_account_id: e.message } }
    end
  end
end
