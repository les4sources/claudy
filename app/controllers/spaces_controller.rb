# Paramètres › Espaces : les salles et les terrains, dans l'ordre du calendrier.
class SpacesController < InertiaController
  include SettingsReactScreen

  before_action :set_space, only: %i[show edit update destroy]

  def index
    render inertia: page_props.index
  end

  # La fiche ne disait rien de plus que le formulaire : l'adresse y mène.
  def show
    redirect_to edit_space_path(@space)
  end

  def new
    render inertia: page_props.form(Space.new)
  end

  def create
    operation = Spaces::CreateService.new
    if operation.run(params)
      redirect_to spaces_path, notice: "L’espace « #{operation.space.name} » a été ajouté."
    else
      refuse(operation.space, new_space_path, operation.error_message)
    end
  end

  def edit
    render inertia: page_props.form(@space)
  end

  def update
    operation = Spaces::UpdateService.new(space: @space)
    if operation.run(params)
      redirect_to spaces_path, notice: "L’espace « #{@space.name} » a été mis à jour."
    else
      refuse(@space, edit_space_path(@space), operation.error_message)
    end
  end

  def destroy
    @space.soft_delete!(validate: false)
    redirect_to spaces_path, status: :see_other, notice: "L’espace « #{@space.name} » a été supprimé."
  end

  private

  def set_space
    @space = Space.find(params[:id])
  end

  def page_props = Settings::SpaceProps.new(view: helpers)
end
