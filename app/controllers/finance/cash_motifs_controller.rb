module Finance
  # Comptabilité > Caisse > Motifs (epic #243, phase 1). Le vocabulaire de la
  # feuille de caisse et son affectation comptable. L'ordre compte : c'est celui
  # de la liste de saisie, qu'on veut du plus fréquent au plus rare.
  #
  # On ne supprime pas un motif, on le désactive : des lignes de caisse passées
  # le portent, et une feuille du mois dernier doit rester lisible. Écrans
  # React ; les données viennent de `Bookkeeping::CashMotifProps`.
  class CashMotifsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_motif, only: %i[edit update move deactivate reactivate]

    def index
      motifs = CashMotif.ordered.includes(:general_account, :team, :legal_entity)
      render inertia: page_props.index(motifs).merge(guide: guide_props)
    end

    def new
      render inertia: page_props.form(CashMotif.new(position: CashMotif.next_position, direction: "in",
                                                    legal_entity: LegalEntity.actives.ordered.first))
    end

    def create
      @motif = CashMotif.new(motif_params)

      if @motif.save
        redirect_to finance_cash_motifs_path, notice: "Motif « #{@motif.label} » créé."
      else
        redirect_to new_finance_cash_motif_path, inertia: { errors: form_errors(@motif) }
      end
    end

    def edit
      render inertia: page_props.form(@motif)
    end

    def update
      if @motif.update(motif_params)
        redirect_to finance_cash_motifs_path, notice: "Motif « #{@motif.label} » mis à jour."
      else
        redirect_to edit_finance_cash_motif_path(@motif), inertia: { errors: form_errors(@motif) }
      end
    end

    # Échange la position avec le motif voisin — le geste minimal pour ranger
    # une liste, sans dépendance de glisser-déposer.
    def move
      @motif.move!(params[:direction])
      redirect_to finance_cash_motifs_path
    end

    def deactivate
      @motif.update(active: false)
      redirect_to finance_cash_motifs_path, notice: "Motif « #{@motif.label} » désactivé."
    end

    def reactivate
      @motif.update(active: true)
      redirect_to finance_cash_motifs_path, notice: "Motif « #{@motif.label} » réactivé."
    end

    private

    def page_props = Bookkeeping::CashMotifProps.new(view: helpers)

    def get_motif = @motif = CashMotif.find(params[:id])

    def motif_params
      params.require(:cash_motif).permit(:label, :direction, :general_account_id,
                                         :team_id, :legal_entity_id, :position, :active)
    end
  end
end
