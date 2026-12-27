# Organisation : les Cycles (accueil, page d'un membre, archives) et l'annuaire
# des pôles.
class OrganisationController < InertiaController
  ARCHIVES_PER_PAGE = 25

  # L'annuaire des pôles (epic #239, phase 3) : des cartes qui mènent à la page
  # du pôle.
  def teams
    render inertia: Teams::DirectoryProps.new(view: helpers).cards
  end

  # L'accueil des Cycles : la charge de chacun, le prochain rassemblement.
  def index
    render inertia: Cycles::HomeProps.new(view: helpers, home: Cycles::Home.new).to_h
  end

  # Les actions d'un membre sur un cycle, celui de référence par défaut.
  def member
    cycle = params[:cycle_id].present? ? Cycle.find(params[:cycle_id]) : Cycle.reference_for
    render inertia: member_props.show(cycle)
  end

  def archives
    filters = { q: params[:q].to_s.strip, category: params[:category].to_s, cycle_id: params[:cycle_id].to_s }
    scope = CycleAction.where(human_id: params[:human_id]).archived.includes(:cycle)
    scope = scope.where(category: filters[:category]) if CycleAction.categories.key?(filters[:category])
    scope = scope.where(cycle_id: filters[:cycle_id]) if filters[:cycle_id].present?
    scope = scope.where("label ILIKE ?", "%#{CycleAction.sanitize_sql_like(filters[:q])}%") if filters[:q].present?
    render inertia: member_props.archives(scope.order(archived_at: :desc).paginate(page: params[:page], per_page: ARCHIVES_PER_PAGE), filters: filters)
  end

  private

  def member_props = Cycles::MemberProps.new(view: helpers, human: Human.find(params[:human_id]))

  def set_presenters
    @organisation_view = true
  end
end
