# Les Cycles (accueil, page d'un membre, archives), en React ; l'annuaire des
# pôles (`teams`) est encore en Slim.
class OrganisationController < InertiaController
  ARCHIVES_PER_PAGE = 25

  breadcrumb "Cycles", :organisation_path, match: :exact

  # L'annuaire des pôles (epic #239, phase 3) : des cartes qui mènent à la page
  # du pôle. Les enfants sont rangés sous leur parent, comme dans les Paramètres.
  def teams
    breadcrumb "Pôles", :organisation_teams_path, match: :exact
    teams = Team.includes(:parent, :children, active_memberships: :human).ordered
    roots, orphans = teams.partition { |team| team.parent_id.nil? }
    @rows = roots.flat_map { |root| [root] + teams.select { |t| t.parent_id == root.id } }
    @rows += orphans.reject { |team| @rows.include?(team) }
    # Les comptes de l'année sur chaque carte (Michael, 2026-10-18) : résultat,
    # budget consommé, factures à valider. Le détail est sur la page du pôle.
    @year = Date.current.year
    @snapshots = Teams::Accounts.snapshots(@rows, year: @year)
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

  # Pour l'écran encore en Slim.
  def set_presenters
    @menu_presenter = Components::MenuPresenter.new(
      active_primary: "organisation"
    )
    @organisation_view = true
  end
end
