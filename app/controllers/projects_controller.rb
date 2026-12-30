# Les projets du collectif. Écrans React, données de `Projects::ListProps`,
# `Projects::SpaceProps` et `Projects::FormProps`. Ce qui s'écrit à l'intérieur
# d'un projet est dans `controllers/projects/`.
class ProjectsController < InertiaController
  before_action :get_project, only: %i[show edit update destroy]

  def index
    render inertia: Projects::ListProps.new(view: helpers, user: current_user).to_h
  end

  # Une page, cinq onglets : `?vue=taches|discussions|notes|documents`, et ce
  # qui y est ouvert (`tache`, `sujet`, `note`).
  def show
    visit = ProjectVisit.record!(project: @project, user: current_user)
    render inertia: Projects::SpaceProps.new(
      view: helpers, project: @project, user: current_user, visit: visit,
      place: params.permit(:vue, :tache, :sujet, :note, :filtre, :parler, :ecrire, :point).to_h.symbolize_keys
    ).to_h
  end

  # Depuis la page d'un pôle, le projet naît dans ce pôle, porté par la
  # personne qui le crée ; les deux restent modifiables.
  def new
    render inertia: form_props(Project.new(team_id: params[:team_id]), carrier_ids: [current_user.human_id].compact)
  end

  def create
    service = Projects::CreateService.new(author: current_user)
    if service.run(params)
      redirect_to project_path(service.project), notice: "Le projet « #{service.project.name} » est lancé."
    else
      refuse(service, new_project_path)
    end
  end

  def edit
    render inertia: form_props(@project, carrier_ids: @project.carrier_ids)
  end

  def update
    service = Projects::UpdateService.new(project: @project)
    if service.run(params)
      redirect_to project_path(@project), notice: "Le projet a été mis à jour."
    else
      refuse(service, edit_project_path(@project))
    end
  end

  def destroy
    if @project.soft_delete!(validate: false)
      redirect_to projects_path, notice: "Le projet « #{@project.name} » a été supprimé."
    else
      redirect_to project_path(@project), alert: "Le projet n’a pas pu être supprimé."
    end
  end

  private

  def get_project
    @project = Project.find(params[:id])
  end

  def form_props(project, carrier_ids:) = Projects::FormProps.new(view: helpers).project(project, carrier_ids: carrier_ids)

  def refuse(service, path)
    errors = service.project.errors.to_hash.transform_values(&:first)
    return redirect_to(path, alert: service.error_message) if errors.empty?

    redirect_to path, inertia: { errors: errors }
  end
end
