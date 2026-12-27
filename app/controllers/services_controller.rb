# Paramètres › Services : les services annexes qu'on ajoute à un séjour.
class ServicesController < InertiaController
  include SettingsReactScreen

  before_action :set_service, only: %i[show edit update destroy]

  def index
    render inertia: page_props.index
  end

  # La fiche ne disait rien de plus que le formulaire : l'adresse y mène.
  def show
    redirect_to edit_service_path(@service)
  end

  def new
    render inertia: page_props.form(Service.new)
  end

  def create
    operation = Services::CreateService.new
    if operation.run(params)
      redirect_to services_path, notice: "Le service « #{operation.service.name} » a été ajouté."
    else
      refuse(operation.service, new_service_path, operation.error_message)
    end
  end

  def edit
    render inertia: page_props.form(@service)
  end

  def update
    operation = Services::UpdateService.new(service: @service)
    if operation.run(params)
      redirect_to services_path, notice: "Le service « #{@service.name} » a été mis à jour."
    else
      refuse(@service, edit_service_path(@service), operation.error_message)
    end
  end

  def destroy
    @service.soft_delete!(validate: false)
    redirect_to services_path, status: :see_other, notice: "Le service « #{@service.name} » a été supprimé."
  end

  private

  def set_service
    @service = Service.find(params[:id])
  end

  def page_props = Settings::ServiceProps.new(view: helpers)
end
