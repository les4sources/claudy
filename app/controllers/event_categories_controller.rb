# Les types d'événements : leur couleur, et leur pôle sur le site.
class EventCategoriesController < InertiaController
  include SettingsReactScreen
  access_section :events

  before_action :set_event_category, only: %i[show edit update destroy]

  def index
    render inertia: page_props.index
  end

  # La fiche ne disait rien de plus que le formulaire : l'adresse y mène.
  def show
    redirect_to edit_event_category_path(@event_category)
  end

  def new
    render inertia: page_props.form(EventCategory.new)
  end

  def create
    operation = EventCategories::CreateService.new
    if operation.run(params)
      redirect_to event_categories_path, notice: "Le type « #{operation.event_category.name} » a été ajouté."
    else
      refuse(operation.event_category, new_event_category_path, operation.error_message)
    end
  end

  def edit
    render inertia: page_props.form(@event_category)
  end

  def update
    operation = EventCategories::UpdateService.new(event_category: @event_category)
    if operation.run(params)
      redirect_to event_categories_path, notice: "Le type « #{@event_category.name} » a été mis à jour."
    else
      refuse(@event_category, edit_event_category_path(@event_category), operation.error_message)
    end
  end

  def destroy
    @event_category.soft_delete!(validate: false)
    redirect_to event_categories_path, status: :see_other, notice: "Le type « #{@event_category.name} » a été supprimé."
  end

  private

  def set_event_category
    @event_category = EventCategory.find(params[:id])
  end

  def page_props = Settings::EventCategoryProps.new(view: helpers)
end
