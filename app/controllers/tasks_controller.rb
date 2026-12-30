# Les tâches d'un projet : ajoutées, cochées et prises en main sur la page du
# projet. Une tâche n'a pas de page à elle : son adresse mène à sa ligne,
# ouverte dans l'onglet Tâches ; seul son formulaire est un écran.
class TasksController < InertiaController
  include ProjectPlace

  before_action :get_task, only: %i[show edit update destroy take leave]

  # Une tâche annulée ne se liste plus : on arrive sur son formulaire.
  def show
    redirect_to @task.status == Task::STATUS_CANCELED ? edit_task_path(@task) : task_place(@task)
  end

  # Sans groupe choisi, la tâche va dans le premier.
  def create
    project = Project.find(params.dig(:task, :project_id))
    params[:task][:bundle_id] = project.default_bundle.id if params[:task][:bundle_id].blank?
    service = Tasks::CreateService.new
    path = back(project_path(project))
    service.run(params) ? redirect_to(path, notice: "Tâche ajoutée.") : refuse_to(path, service.task, service.error_message)
  end

  def edit
    render inertia: Projects::FormProps.new(view: helpers).task(@task)
  end

  # Cocher une tâche (`status` seul) laisse sur la page où on l'a cochée.
  def update
    service = Tasks::UpdateService.new(task: @task)
    if service.run(params)
      return redirect_to(back(task_place(@task))) if params[:task].keys == %w[status]

      redirect_to @task.status == Task::STATUS_CANCELED ? project_path(@task.project_id, vue: "taches") : task_place(@task), notice: "La tâche a été mise à jour."
    else
      refuse_to(edit_task_path(@task), service.task, service.error_message)
    end
  end

  def take
    human = current_user.linked_human
    return redirect_to(back(task_place(@task)), alert: "Ton compte n’est relié à aucun membre.") if human.nil?

    @task.humans << human unless @task.humans.include?(human)
    redirect_to back(task_place(@task)), notice: "Tu t’occupes de « #{@task.name} »."
  end

  def leave
    @task.humans.delete(*@task.humans.select { |human| human.id == current_user.human_id })
    redirect_to back(task_place(@task)), notice: ("« #{@task.name} » cherche quelqu’un." if @task.humans.empty?)
  end

  def destroy
    if @task.soft_delete!(validate: false)
      redirect_to project_path(@task.project_id, vue: "taches"), notice: "La tâche « #{@task.name} » a été supprimée."
    else
      redirect_to task_place(@task), alert: "La tâche n’a pas pu être supprimée."
    end
  end

  private

  def get_task
    @task = Task.find(params[:id])
  end

  def back(fallback) = (request.referer.present? && url_from(request.referer)) || fallback
end
