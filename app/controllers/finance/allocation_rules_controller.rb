module Finance
  # Les règles d'affectation (issue #183). Elles proposent, elles ne décident
  # jamais — et le compteur d'acceptations / refus de chaque règle est là pour
  # qu'on puisse juger, dans six mois, si elle mérite encore d'exister. Écrans
  # React ; les données viennent de `Bookkeeping::AllocationRuleProps`.
  class AllocationRulesController < ::InertiaController
    include AccountingReactScreen

    before_action :get_rule, only: [:edit, :update, :destroy, :move]

    def index
      rules = AllocationRule.ordered.includes(:general_account, :team, :legal_entity, :cash_account)
      render inertia: page_props.index(rules).merge(guide: guide_props)
    end

    def new
      render inertia: page_props.form(AllocationRule.new(confidence: 80, position: (AllocationRule.maximum(:position) || 0) + 1,
                                                         legal_entity: LegalEntity.actives.ordered.first))
    end

    def create
      @rule = AllocationRule.new(rule_params)
      resultat = Finance::ApplyAllocationRule.new(rule: @rule, whodunnit: current_user&.email).run!
      redirect_to finance_allocation_rules_path,
                  notice: "Règle « #{@rule.label} » créée — #{resultat.proposed} ligne(s) reçoivent sa suggestion."
    rescue ActiveRecord::RecordInvalid
      redirect_to new_finance_allocation_rule_path, inertia: { errors: form_errors(@rule) }
    end

    def edit
      render inertia: page_props.form(@rule)
    end

    # Les suggestions encore en attente suivent la règle corrigée : celles
    # qu'elle ne justifie plus disparaissent, les nouvelles apparaissent.
    def update
      @rule.assign_attributes(rule_params)
      resultat = Finance::ApplyAllocationRule.new(rule: @rule, whodunnit: current_user&.email).run!
      redirect_to finance_allocation_rules_path,
                  notice: "Règle mise à jour — #{resultat.proposed} ligne(s) reçoivent sa suggestion."
    rescue ActiveRecord::RecordInvalid
      redirect_to edit_finance_allocation_rule_path(@rule), inertia: { errors: form_errors(@rule) }
    end

    # L'ordre est signifiant : la première règle qui matche gagne, ce qui permet
    # de poser une règle très spécifique avant une règle générale.
    def move
      direction = params[:direction] == "up" ? -1 : 1
      voisine = AllocationRule.ordered.where.not(id: @rule.id)
                              .send(direction.negative? ? :where : :where,
                                    direction.negative? ? ["position <= ?", @rule.position] : ["position >= ?", @rule.position])
      voisine = direction.negative? ? voisine.order(position: :desc).first : voisine.order(:position).first

      if voisine
        position = voisine.position
        voisine.update!(position: @rule.position)
        @rule.update!(position: position)
      end

      redirect_to finance_allocation_rules_path
    end

    def destroy
      @rule.destroy
      redirect_to finance_allocation_rules_path, notice: "Règle supprimée."
    end

    private

    def page_props = Bookkeeping::AllocationRuleProps.new(view: helpers)

    def get_rule = @rule = AllocationRule.find(params[:id])

    def rule_params
      permitted = params.require(:allocation_rule).permit(
        :label, :position, :active, :counterparty_iban, :counterparty_name_contains,
        :communication_contains, :transaction_code, :direction, :confidence,
        :general_account_id, :analytic_account_id, :team_id, :legal_entity_id,
        :event_id, :cash_account_id, :min_amount, :max_amount
      )
      %w[min max].each do |borne|
        valeur = permitted.delete(:"#{borne}_amount")
        permitted[:"#{borne}_amount_cents"] = valeur.present? ? Monetize.parse(valeur.to_s).cents : nil
      end
      permitted
    end
  end
end
