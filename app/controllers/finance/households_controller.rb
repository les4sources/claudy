module Finance
  # CRUD minimal des ménages (issue #155). Les membres se saisissent en même
  # temps que le ménage : c'est leur période de présence qui fera foi quand on
  # recalculera « 10 €/adulte » pour un mois passé. Écrans React ; les données
  # viennent de `Households::PageProps`.
  class HouseholdsController < ::InertiaController
    include AccountsReactScreen

    before_action :get_household, only: [:show, :edit, :update, :destroy]

    def index
      render inertia: page_props.index(Household.ordered.includes(:household_members))
    end

    def show
      render inertia: page_props.show(@household)
    end

    def new
      render inertia: page_props.form(Household.new(kind: "resident", moved_in_on: Date.current))
    end

    def create
      household = Household.new(household_params)

      if household.save
        redirect_to finance_household_path(household), notice: "Le ménage « #{household.name} » a été créé."
      else
        redirect_to new_finance_household_path, inertia: { errors: household_errors(household) }
      end
    end

    def edit
      render inertia: page_props.form(@household)
    end

    def update
      if @household.update(household_params)
        redirect_to finance_household_path(@household), notice: "Le ménage a été mis à jour."
      else
        redirect_to edit_finance_household_path(@household), inertia: { errors: household_errors(@household) }
      end
    end

    def destroy
      if @household.member_accounts.exists?
        redirect_to finance_household_path(@household),
                    alert: "Ce ménage porte encore un compte : supprime d'abord le compte."
      else
        @household.soft_delete!(validate: false)
        redirect_to finance_households_path, notice: "Le ménage « #{@household.name} » a été supprimé."
      end
    end

    private

    def page_props = Households::PageProps.new(view: helpers)

    def get_household
      @household = Household.find(params[:id])
    end

    # Une erreur d'une personne se dit avec son nom : il peut y en avoir cinq.
    def household_errors(household)
      errors = form_errors(household).reject { |key, _| key.to_s.start_with?("household_members") }
      members = household.household_members.reject { |member| member.errors.empty? }
      return errors if members.empty?

      errors.merge(members: members.map { |member| "#{member.name} : #{member.errors.full_messages.to_sentence}" }.join(" · "))
    end

    def household_params
      params.require(:household).permit(
        :name, :kind, :moved_in_on, :moved_out_on, :notes,
        household_members_attributes: [:id, :name, :kind, :human_id, :born_on, :started_on, :ended_on, :_destroy]
      )
    end
  end
end
