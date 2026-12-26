# Le registre des décisions du collectif, en React (`Decisions::PageProps`).
class DecisionsController < InertiaController
  before_action :set_decision, only: %i[show edit update destroy]

  def index
    render inertia: page_props.index(query: params[:q].to_s.strip, page: params[:page])
  end

  def show
    render inertia: page_props.show(@decision)
  end

  # `?gathering_id=` et `?agenda_item_id=` : d'où vient la décision.
  def new
    gathering = chosen_gathering
    agenda_item = gathering&.agenda_items&.find_by(id: params[:agenda_item_id])
    decision = Decision.new(gathering: gathering, agenda_item: agenda_item, taken_at: gathering&.starts_at&.to_date || Date.current)
    render inertia: page_props.form(decision)
  end

  # Deux portes : le formulaire complet (`full_form`), qui mène à la fiche, et le
  # petit formulaire de la page d'un rassemblement, où l'on reste.
  def create
    service = Decisions::CreateService.new(recorded_by: current_human)
    gathering_page = params[:full_form].blank? && origin_gathering_path
    if service.run(params)
      redirect_to gathering_page || decision_path(service.decision), notice: "La décision a été consignée."
    elsif gathering_page
      redirect_to gathering_page, alert: service.error_message
    else
      refuse(service, new_decision_path(params.fetch(:decision, {}).permit(:gathering_id, :agenda_item_id).to_h.compact_blank))
    end
  end

  # Un autre rassemblement choisi dans la liste (`?gathering_id=`) : la page
  # redemande ses points d'ODJ.
  def edit
    render inertia: page_props.form(@decision, gathering: params.key?(:gathering_id) ? chosen_gathering : @decision.gathering)
  end

  def update
    service = Decisions::UpdateService.new(decision: @decision)
    if service.run(params)
      redirect_to decision_path(@decision), notice: "La décision a été mise à jour."
    else
      refuse(service, edit_decision_path(@decision))
    end
  end

  def destroy
    @decision.soft_delete!(validate: false)
    redirect_to organisation_decisions_path, status: :see_other, notice: "La décision a été supprimée."
  end

  private

  def set_decision
    @decision = Decision.find(params[:id])
  end

  def chosen_gathering = params[:gathering_id].presence && Gathering.find_by(id: params[:gathering_id])

  def origin_gathering_path
    gathering = Gathering.find_by(id: params.dig(:decision, :gathering_id))
    gathering_path(gathering) if gathering
  end

  def page_props = Decisions::PageProps.new(view: helpers, current_user: current_user)

  def refuse(service, path)
    errors = service.decision.errors.to_hash.transform_values(&:first)
    return redirect_to(path, alert: service.error_message) if errors.empty?

    redirect_to path, inertia: { errors: errors }
  end

  # Le registre vit dans la section « Cycles » : sa barre d'onglets.
  def set_presenters
    @organisation_view = true
  end
end
