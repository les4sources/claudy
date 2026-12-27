# Paramètres › Objets à louer.
class RentalItemsController < InertiaController
  include SettingsReactScreen

  before_action :set_rental_item, only: %i[show edit update destroy]

  def index
    render inertia: page_props.index
  end

  # La fiche ne disait rien de plus que le formulaire : l'adresse y mène.
  def show
    redirect_to edit_rental_item_path(@rental_item)
  end

  def new
    render inertia: page_props.form(RentalItem.new)
  end

  def create
    operation = RentalItems::CreateService.new
    if operation.run(params)
      redirect_to rental_items_path, notice: "L’objet « #{operation.rental_item.name} » a été ajouté."
    else
      refuse(operation.rental_item, new_rental_item_path, operation.error_message)
    end
  end

  def edit
    render inertia: page_props.form(@rental_item)
  end

  def update
    operation = RentalItems::UpdateService.new(rental_item: @rental_item)
    if operation.run(params)
      redirect_to rental_items_path, notice: "L’objet « #{@rental_item.name} » a été mis à jour."
    else
      refuse(@rental_item, edit_rental_item_path(@rental_item), operation.error_message)
    end
  end

  def destroy
    @rental_item.soft_delete!(validate: false)
    redirect_to rental_items_path, status: :see_other, notice: "L’objet « #{@rental_item.name} » a été supprimé."
  end

  private

  def set_rental_item
    @rental_item = RentalItem.find(params[:id])
  end

  def page_props = Settings::RentalItemProps.new(view: helpers)
end
