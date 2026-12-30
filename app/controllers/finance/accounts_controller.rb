module Finance
  # Comptes courants — ménages, personnes et entités (issue #155). Écrans React ;
  # les données viennent de `MemberAccounts::PageProps`.
  class AccountsController < ::InertiaController
    include AccountsReactScreen

    before_action :get_account, only: [:show, :edit, :update, :destroy, :poste, :mois, :retrospective]

    FILTERS = %w[active inactive all].freeze

    def index
      filter = params[:filter].presence_in(FILTERS) || "active"
      render inertia: page_props.index(MemberAccounts::Summary.new(filtered_scope(filter)).accounts, filter: filter)
    end

    def show
      render_account
    end

    # Le détail d'un poste encore dû et celui d'une case de la frise : la même
    # page, sa fenêtre ouverte. Chacun a son adresse, qui se partage et se
    # recharge.
    def poste
      poste = outstanding.poste(params[:flow])
      return redirect_to finance_account_path(@account), alert: "Ce poste n'a plus rien à régler." if poste.nil?

      render_account(detail: page_props.poste(poste))
    end

    def mois
      month = Date.strptime(params[:mois].to_s, "%Y-%m")
      flow = params[:flow].to_s
      strip = year_strip(month.year)
      kase = strip.case_de(flow, month) if MemberAccounts::Outstanding::POSTES.include?(flow)
      return redirect_to finance_account_path(@account), alert: "Rien n'a été facturé sur ce poste ce mois-là." unless kase&.detail?

      render_account(strip: strip, detail: page_props.month(kase, strip.lignes_du_mois(flow, month)))
    rescue Date::Error
      redirect_to finance_account_path(@account), alert: "Mois inconnu."
    end

    # La lecture agrégée d'un compte : le rythme, la répartition, ce qui revient
    # le plus. `periode` vient de l'URL et se valide dans le service — une URL
    # bricolée retombe sur la fenêtre glissante, elle ne rend pas une 500.
    def retrospective
      reading = MemberAccounts::Retrospective.new(@account, periode: params[:periode])
      render inertia: MemberAccounts::ReadingProps.new(view: helpers, account: @account, reading: reading).to_props
    end

    def new
      render inertia: page_props.form(MemberAccount.new(kind: "household", active: true))
    end

    def create
      account = MemberAccount.new(account_params)

      if account.save
        redirect_to finance_account_path(account), notice: "Le compte « #{account.name} » a été créé."
      else
        redirect_to new_finance_account_path, inertia: { errors: form_errors(account) }
      end
    end

    def edit
      render inertia: page_props.form(@account)
    end

    def update
      if @account.update(account_params)
        redirect_to finance_account_path(@account), notice: "Le compte a été mis à jour."
      else
        redirect_to edit_finance_account_path(@account), inertia: { errors: form_errors(@account) }
      end
    end

    def destroy
      @account.soft_delete!(validate: false)
      redirect_to finance_accounts_path, notice: "Le compte « #{@account.name} » a été supprimé."
    end

    private

    def render_account(strip: year_strip(params[:annee]), detail: nil)
      render inertia: "finance/accounts/show",
             props: page_props.show(@account, outstanding: outstanding, strip: strip).merge(detail: detail)
    end

    def page_props = @page_props ||= MemberAccounts::PageProps.new(view: helpers)
    def outstanding = @outstanding ||= MemberAccounts::Outstanding.new(@account)
    def year_strip(year) = MemberAccounts::YearStrip.new(@account, annee: year, outstanding: outstanding)

    def get_account
      @account = MemberAccount.find(params[:id])
    end

    def filtered_scope(filter)
      accounts = MemberAccount.ordered.includes(:human, household: { household_members: :human })
      case filter
      when "inactive" then accounts.inactives
      when "all"      then accounts
      else                 accounts.actives
      end
    end

    # `code` n'est PAS éditable : la séquence n'est jamais réattribuée.
    #
    # L'ancre qui ne correspond pas au type est remise à zéro ici : changer un
    # compte de « ménage » à « entité » ne doit pas buter sur la contrainte CHECK
    # à cause d'un `household_id` resté dans le formulaire.
    def account_params
      attrs = params.require(:member_account).permit(
        :kind, :household_id, :human_id, :name, :contact_email,
        :opening_balance_on, :active, :on_bar_sheet
      )

      attrs[:human_id] = nil unless attrs[:kind] == "human"
      attrs[:household_id] = nil unless attrs[:kind] == "household"
      attrs.merge(opening_balance_cents: submitted_opening_balance_cents)
    end

    # Saisi en euros (virgule tolérée), stocké en cents. Vide = 0.
    def submitted_opening_balance_cents
      raw = params.dig(:member_account, :opening_balance_euros).to_s.strip.tr(",", ".")
      return 0 unless raw.match?(/\A-?\d+(\.\d+)?\z/)

      (raw.to_f * 100).round
    end
  end
end
