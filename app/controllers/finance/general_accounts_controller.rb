module Finance
  # Le plan comptable, éditable. C'est un référentiel de DÉPART : le plan réel de
  # la Fondation appartient au comptable, et cet écran existe pour qu'il le
  # corrige sans qu'on ait à écrire une migration. Écrans React ; les données
  # viennent de `Bookkeeping::GeneralAccountProps`.
  class GeneralAccountsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_account, only: [:edit, :update, :destroy]

    def index
      klass = params[:klass].presence
      accounts = GeneralAccount.ordered
      accounts = accounts.in_class(klass) if klass
      render inertia: page_props.index(accounts, klass: klass&.to_i).merge(guide: guide_props)
    end

    def new
      klass = (params[:klass].presence || 6).to_i
      render inertia: page_props.form(GeneralAccount.new(klass: klass, nature: GeneralAccount::NATURE_BY_KLASS[klass]))
    end

    def create
      @account = GeneralAccount.new(account_params)

      if @account.save
        redirect_to finance_general_accounts_path, notice: "Compte #{@account.code} créé."
      else
        redirect_to new_finance_general_account_path, inertia: { errors: form_errors(@account) }
      end
    end

    def edit
      render inertia: page_props.form(@account)
    end

    def update
      if @account.update(account_params)
        redirect_to finance_general_accounts_path, notice: "Compte #{@account.code} mis à jour."
      else
        redirect_to edit_finance_general_account_path(@account), inertia: { errors: form_errors(@account) }
      end
    end

    # Un compte déjà mouvementé ne se supprime pas — `restrict_with_error` le
    # refuse, et c'est voulu : il se désactive.
    def destroy
      if @account.destroy
        redirect_to finance_general_accounts_path, notice: "Compte supprimé."
      else
        redirect_to finance_general_accounts_path,
                    alert: "Ce compte porte des écritures — désactive-le plutôt que de le supprimer."
      end
    end

    private

    def page_props = Bookkeeping::GeneralAccountProps.new(view: helpers)

    def get_account = @account = GeneralAccount.find(params[:id])

    def account_params
      params.require(:general_account).permit(:code, :name, :klass, :nature, :reconcilable, :long_term, :active)
    end
  end
end
