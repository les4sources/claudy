# Les groupes de tâches d'un projet, créés et renommés sur la page du projet.
class BundlesController < InertiaController
  before_action :get_bundle, only: %i[update destroy]

  def create
    service = Bundles::CreateService.new
    refusal = service.error_message unless service.run(params)
    redirect_to path_for(service.bundle), alert: refusal
  end

  def update
    service = Bundles::UpdateService.new(bundle: @bundle)
    refusal = service.error_message unless service.run(params)
    redirect_to path_for(@bundle), alert: refusal
  end

  def destroy
    @bundle.soft_delete!(validate: false)
    redirect_to path_for(@bundle), notice: "Le groupe « #{@bundle.name} » a été supprimé."
  end

  private

  def get_bundle
    @bundle = Bundle.find(params[:id])
  end

  def path_for(bundle)
    return project_path(bundle.project, vue: "taches") if bundle.project

    bundle.team ? team_path(bundle.team) : projects_path
  end
end
