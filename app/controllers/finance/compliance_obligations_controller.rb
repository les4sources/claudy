module Finance
  # Les règles de l'échéancier comptable. Enregistrer une règle génère tout de
  # suite ses échéances : on voit ce qu'on vient de décrire, pas une promesse
  # que la tâche de nuit tiendra peut-être. Écrans React ; les données viennent
  # de `Bookkeeping::ObligationProps`.
  class ComplianceObligationsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_obligation, only: %i[edit update]

    def index
      render inertia: page_props.index.merge(guide: guide_props)
    end

    def new
      render inertia: page_props.form(ComplianceObligation.new(frequency: "yearly", covers: "previous", active: true,
                                                               first_due_on: Date.current, responsible_user: current_user))
    end

    def create
      obligation = ComplianceObligation.new(obligation_params)

      if obligation.save
        redirect_to finance_compliance_obligations_path, notice: "« #{obligation.title} » est enregistrée — #{generate(obligation)}."
      else
        redirect_to new_finance_compliance_obligation_path, inertia: { errors: form_errors(obligation) }
      end
    end

    def edit
      render inertia: page_props.form(@obligation)
    end

    def update
      if @obligation.update(obligation_params)
        redirect_to finance_compliance_obligations_path, notice: "« #{@obligation.title} » est mise à jour — #{generate(@obligation)}."
      else
        redirect_to edit_finance_compliance_obligation_path(@obligation), inertia: { errors: form_errors(@obligation) }
      end
    end

    private

    def page_props = Bookkeeping::ObligationProps.new(view: helpers)

    def get_obligation
      @obligation = ComplianceObligation.find(params[:id])
    end

    def generate(obligation)
      ComplianceDeadlines::Generate.new(obligations: ComplianceObligation.where(id: obligation.id)).run!
    end

    def obligation_params
      params.require(:compliance_obligation).permit(:title, :legal_entity_id, :frequency, :first_due_on, :ends_on,
                                                    :covers, :payment, :responsible_user_id, :instructions, :active)
    end
  end
end
