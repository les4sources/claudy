module Finance
  # Le plan comptable, éditable. C'est un référentiel de DÉPART : le plan réel de
  # la Fondation appartient au comptable, et cet écran existe pour qu'il le
  # corrige sans qu'on ait à écrire une migration. Écrans React ; les données
  # viennent de `Bookkeeping::GeneralAccountProps`.
  class GeneralAccountsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_account, only: [:edit, :update, :activation, :destroy]

    # Avec le nombre d'écritures de l'année choisie, pour repérer les comptes
    # qui ne servent plus (Gaëlle, 2026-12-29).
    def index
      usage = Accounting::ChartUsage.new(year: chosen_year)
      klass = (1..7).find { |n| n == params[:klass].to_i }
      accounts = klass ? GeneralAccount.ordered.in_class(klass) : GeneralAccount.ordered
      render inertia: page_props.index(accounts.to_a, usage: usage, klass: klass, filter: allowed(:usage, Accounting::ChartUsage::FILTERS),
                                                      sort: allowed(:tri, Accounting::ChartUsage::SORTS) || "code", descending: params[:sens] == "desc")
                                .merge(guide: guide_props)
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

    # Écarter un ancien compte, ou le reprendre, depuis la liste : on y revient
    # avec ses filtres. Il quitte les listes de choix, ses écritures restent.
    def activation
      @account.update!(active: params[:active].to_s == "true")
      redirect_back_or_to finance_general_accounts_path,
                          notice: @account.active? ? "Compte #{@account.code} réactivé." : "Compte #{@account.code} désactivé."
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

    def allowed(name, values) = values.find { |value| value == params[name] }

    def chosen_year
      Accounting::ChartUsage.years.find { |year| year == params[:annee].to_i } || Accounting::ChartUsage.default_year
    end

    def get_account = @account = GeneralAccount.find(params[:id])

    def account_params
      params.require(:general_account).permit(:code, :name, :klass, :nature, :reconcilable, :long_term, :active)
    end
  end
end
