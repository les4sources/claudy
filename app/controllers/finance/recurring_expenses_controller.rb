module Finance
  # Comptabilité › Charges fixes (2026-09-30).
  #
  # Ce que la maison paie à intervalle régulier — Voo, une assurance, un
  # emprunt — écrit une fois pour que la trésorerie le projette. Une charge se
  # crée ici directement (un prélèvement sans facture encodée) ou depuis une
  # facture d'achat (« Cette charge revient »), qui préremplit le formulaire.
  # Écrans React ; les données viennent de `Bookkeeping::RecurringExpenseProps`.
  class RecurringExpensesController < ::InertiaController
    include AccountingReactScreen

    before_action :get_recurring_expense, only: %i[edit update destroy]
    before_action :load_entity_filter, only: :index

    def index
      render inertia: page_props.index(entity: @entity).merge(guide: guide_props, entities: entity_segments)
    end

    def new
      render inertia: page_props.form(
        RecurringExpense.new({ legal_entity: default_entity, frequency: "monthly" }.merge(prefill_params.to_h.symbolize_keys))
      )
    end

    def create
      expense = RecurringExpense.new(recurring_expense_params)

      if expense.save
        redirect_to finance_recurring_expenses_path, notice: "Charge « #{expense.label} » créée."
      else
        redirect_to new_finance_recurring_expense_path, inertia: { errors: form_errors(expense) }
      end
    end

    def edit
      render inertia: page_props.form(@recurring_expense)
    end

    def update
      if @recurring_expense.update(recurring_expense_params)
        redirect_to finance_recurring_expenses_path, notice: "Charge « #{@recurring_expense.label} » mise à jour."
      else
        redirect_to edit_finance_recurring_expense_path(@recurring_expense), inertia: { errors: form_errors(@recurring_expense) }
      end
    end

    # Une prévision ne porte aucune écriture : la supprimer n'efface aucun fait.
    # Soft delete tout de même, pour que PaperTrail garde la trace.
    def destroy
      @recurring_expense.soft_delete!(validate: false)
      redirect_to finance_recurring_expenses_path, notice: "Charge « #{@recurring_expense.label} » supprimée."
    end

    private

    def page_props = Bookkeeping::RecurringExpenseProps.new(view: helpers)

    def get_recurring_expense = @recurring_expense = RecurringExpense.find(params[:id])

    # La Fondation par défaut : c'est la seule entité dont Claudy tient les
    # comptes de trésorerie.
    def default_entity = LegalEntity.actives.find_by(form: "foundation")

    PERMITTED = %i[legal_entity_id third_party_id general_account_id label amount
                   frequency first_due_on ends_on active notes].freeze

    def recurring_expense_params
      params.require(:recurring_expense).permit(*PERMITTED)
    end

    def prefill_params
      params.fetch(:recurring_expense, {}).permit(*PERMITTED)
    end
  end
end
