module Finance
  # Les comptes de trésorerie et leur IBAN (Michael, 2026-10-19). La page Import
  # CODA prévenait qu'un compte n'avait pas d'IBAN sans qu'aucun écran ne permît
  # de le poser : il fallait passer par le connecteur. Seul l'IBAN se corrige
  # ici — c'est lui qui relie un relevé à son compte. Une caisse ou un compte
  # Stripe ne reçoit pas de relevé bancaire : il n'a rien à saisir. Écrans
  # React ; les données viennent de `Bookkeeping::CashAccountProps`.
  class CashAccountsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_account, only: [:edit, :update]

    def index
      accounts = CashAccount.ordered.includes(:legal_entity, :general_account)
      render inertia: { guide: guide_props, accounts: page_props.list(accounts) }
    end

    def edit
      render inertia: page_props.form(@account)
    end

    def update
      @account.iban = CashAccount.format_iban(params.dig(:cash_account, :iban))

      if @account.save(context: :iban_entry)
        redirect_to finance_cash_accounts_path, notice: "IBAN de « #{@account.name} » enregistré."
      else
        redirect_to edit_finance_cash_account_path(@account), inertia: { errors: form_errors(@account) }
      end
    end

    private

    def page_props = Bookkeeping::CashAccountProps.new(view: helpers)

    def get_account = @account = CashAccount.where(kind: "bank").find(params[:id])
  end
end
