module Finance
  # L'échéancier comptable (Michael, 2026-09-28) — ce qui vivait dans la base
  # Notion « Échéancier comptable ».
  #
  # L'écran répond à une question : qu'est-ce qui tombe, et qu'est-ce qui est
  # déjà passé sans avoir été fait ? D'où l'ordre : le retard d'abord, puis les
  # trente prochains jours, puis le reste de l'horizon. Écrans React ; les
  # données viennent de `Bookkeeping::DeadlineProps`.
  class ComplianceDeadlinesController < ::InertiaController
    include AccountingReactScreen

    # Lue aussi par `Finance::PayableQueue` (les paiements attendus).
    SOON_DAYS = 30

    before_action :get_deadline, only: %i[show update start close reopen]

    def index
      load_entity_filter(:entity)
      render inertia: page_props.index(entity: @entity).merge(guide: guide_props, entities: entity_segments(param: :entity))
    end

    def show
      render inertia: page_props.show(@deadline)
    end

    def update
      if @deadline.update(deadline_params)
        redirect_to finance_compliance_deadline_path(@deadline), notice: "L'échéance a été mise à jour."
      else
        redirect_to finance_compliance_deadline_path(@deadline), inertia: { errors: form_errors(@deadline) }
      end
    end

    def start
      @deadline.update!(status: "in_progress")
      redirect_back_or_to finance_compliance_deadline_path(@deadline), notice: "« #{@deadline.display_title} » est en cours."
    end

    # « Fait » ou « Sans objet ». Une échéance de paiement se clôt par sa
    # facture : la cocher à la main ferait mentir le rapprochement, d'où le refus
    # tant qu'une facture est liée.
    def close
      status = params[:status].presence_in(ComplianceDeadline::CLOSED_STATUSES) || "done"
      if @deadline.purchase_invoice.present?
        return redirect_back_or_to finance_compliance_deadline_path(@deadline),
                                   alert: "Cette échéance se solde par sa facture : elle sera faite quand la facture sera payée."
      end

      @deadline.close!(status: status, user: current_user)
      label = ComplianceDeadline::STATUS_LABELS.fetch(status).downcase
      redirect_back_or_to finance_compliance_deadlines_path, notice: "« #{@deadline.display_title} » : #{label}."
    end

    def reopen
      @deadline.reopen!
      redirect_back_or_to finance_compliance_deadline_path(@deadline), notice: "L'échéance est rouverte."
    end

    private

    def page_props = Bookkeeping::DeadlineProps.new(view: helpers)

    def get_deadline
      @deadline = ComplianceDeadline.includes(compliance_obligation: :legal_entity).find(params[:id])
    end

    def deadline_params
      params.require(:compliance_deadline).permit(:due_on, :note, :proof, :purchase_invoice_id)
    end
  end
end
