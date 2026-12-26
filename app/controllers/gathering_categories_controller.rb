# Les types de rassemblements, en React (`GatheringCategories::PageProps`) : la
# liste dit tout d'un type, un clic ouvre son formulaire.
class GatheringCategoriesController < InertiaController
  before_action :set_gathering_category, only: %i[show edit update destroy]

  def index
    render inertia: page_props.index
  end

  # La fiche ne disait rien de plus que la liste : l'adresse mène au formulaire.
  def show
    redirect_to edit_gathering_category_path(@gathering_category)
  end

  def new
    render inertia: page_props.form(GatheringCategory.new)
  end

  def create
    service = GatheringCategories::CreateService.new
    if service.run(params)
      redirect_to gathering_categories_path, notice: "Le type « #{service.gathering_category.name} » a été créé."
    else
      refuse(service, new_gathering_category_path)
    end
  end

  def edit
    render inertia: page_props.form(@gathering_category)
  end

  def update
    service = GatheringCategories::UpdateService.new(gathering_category: @gathering_category)
    if service.run(params)
      redirect_to gathering_categories_path, notice: "Le type « #{@gathering_category.name} » a été mis à jour."
    else
      refuse(service, edit_gathering_category_path(@gathering_category))
    end
  end

  def destroy
    @gathering_category.soft_delete!(validate: false)
    redirect_to gathering_categories_path, status: :see_other, notice: "Le type « #{@gathering_category.name} » a été supprimé."
  end

  private

  def set_gathering_category
    @gathering_category = GatheringCategory.find(params[:id])
  end

  def page_props = GatheringCategories::PageProps.new(view: helpers)

  def refuse(service, path)
    errors = service.gathering_category.errors.to_hash.transform_values(&:first)
    return redirect_to(path, alert: service.error_message) if errors.empty?

    redirect_to path, inertia: { errors: errors }
  end
end
