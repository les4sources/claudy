# Les pôles se CONFIGURENT dans les Paramètres et se LISENT dans Organisation
# (epic #239, décision 1) : `show` est la page du pôle, tout le reste est du
# réglage.
class TeamsController < InertiaController
  include SettingsReactScreen

  before_action :set_team, only: %i[show edit update destroy]

  def index
    render inertia: Teams::DirectoryProps.new(view: helpers).settings
  end

  def show
    render inertia: Teams::PageProps.new(view: helpers, team: @team).show(year: requested_year)
  end

  def new
    render inertia: page_props.form(Team.new)
  end

  def create
    service = Teams::CreateService.new
    if service.run(params)
      redirect_to team_path(service.team), notice: "Le pôle « #{service.team.name} » est créé."
    else
      refuse(service.team, new_team_path, service.error_message)
    end
  end

  def edit
    render inertia: page_props.form(@team)
  end

  def update
    service = Teams::UpdateService.new(team: @team)
    if service.run(params)
      redirect_to team_path(@team), notice: "Le pôle « #{@team.name} » est à jour."
    else
      refuse(@team, edit_team_path(@team), service.error_message)
    end
  end

  def destroy
    @team.soft_delete!(validate: false)
    redirect_to teams_path, status: :see_other, notice: "Le pôle « #{@team.name} » est supprimé."
  end

  private

  def set_team
    @team = Team.find(params[:id])
  end

  # L'année civile demandée, l'année en cours par défaut. Une valeur absurde
  # retombe sur l'année en cours plutôt que d'afficher des zéros.
  def requested_year
    year = params[:year].to_i
    (2000..2100).cover?(year) ? year : Date.current.year
  end

  def set_presenters
    return super unless action_name == "show"

    @organisation_view = true
  end

  def page_props = Settings::TeamProps.new(view: helpers)
end
