# Les projets du collectif (façon Basecamp, Michael 2026-10-24). Écrans React,
# données de `Projects::PageProps`.
class ProjectsController < InertiaController
  before_action :get_project, only: %i[show edit update destroy]

  # Rangés par pôle (Michael, 2026-10-19) ; les projets d'avant, sans pôle,
  # viennent en dernier pour qu'on les rattache.
  def index
    render inertia: page_props.index(Projects::Home.new(human: current_user.linked_human, view: params[:vue]))
  end

  def show
    render inertia: page_props.show(Projects::Sheet.new(project: @project))
  end

  # Depuis la page d'un pôle, le projet naît dans ce pôle, porté par la
  # personne qui le crée ; les deux restent modifiables.
  def new
    render inertia: page_props.form(Project.new(team_id: params[:team_id], human: current_user&.human))
  end

  def create
    service = Projects::CreateService.new
    if service.run(params)
      redirect_to project_path(service.project), notice: "Le projet « #{service.project.name} » est lancé."
    else
      refuse(service, new_project_path)
    end
  end

  def edit
    render inertia: page_props.form(@project)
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

  def page_props = Projects::PageProps.new(view: helpers, current_user: current_user)

  def refuse(service, path)
    errors = service.project.errors.to_hash.transform_values(&:first)
    return redirect_to(path, alert: service.error_message) if errors.empty?

    redirect_to path, inertia: { errors: errors }
  end
end
