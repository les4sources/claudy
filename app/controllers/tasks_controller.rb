# Les actions d'un projet : ajoutées et cochées sur la page du projet, avec leur
# fiche et leur formulaire. Écrans React, données de `Projects::PageProps`.
class TasksController < InertiaController
  before_action :get_task, only: %i[show edit update destroy]

  def show
    render inertia: page_props.task(@task)
  end

  def create
    service = Tasks::CreateService.new
    created = service.run(params)
    path = service.task.project ? project_path(service.task.project) : projects_path
    created ? redirect_to(path) : refuse(service, path)
  end

  def edit
    render inertia: page_props.task_form(@task)
  end

  # Cocher une action (`status` seul) laisse sur la page où on l'a cochée.
  def update
    service = Tasks::UpdateService.new(task: @task)
    if service.run(params)
      return redirect_back_or_to(task_path(@task)) if params[:task].keys == %w[status]

      redirect_to task_path(@task), notice: "L’action a été mise à jour."
    else
      refuse(service, edit_task_path(@task))
    end
  end

  def destroy
    if @task.soft_delete!(validate: false)
      redirect_to (@task.project ? project_path(@task.project) : projects_path), notice: "L’action « #{@task.name} » a été supprimée."
    else
      redirect_to task_path(@task), alert: "L’action n’a pas pu être supprimée."
    end
  end

  private

  def get_task
    @task = Task.find(params[:id])
  end

  def page_props = Projects::PageProps.new(view: helpers, current_user: current_user)

  def refuse(service, path)
    errors = service.task.errors.to_hash.transform_values(&:first)
    return redirect_to(path, alert: service.error_message) if errors.empty?

    redirect_to path, inertia: { errors: errors }
  end
end
