# Paramètres › Produits.
class ProductsController < InertiaController
  include SettingsReactScreen

  before_action :set_product, only: %i[show edit update destroy]

  def index
    render inertia: page_props.index
  end

  # La fiche ne disait rien de plus que le formulaire : l'adresse y mène.
  def show
    redirect_to edit_product_path(@product)
  end

  def new
    render inertia: page_props.form(Product.new)
  end

  def create
    operation = Products::CreateService.new
    if operation.run(params)
      redirect_to products_path, notice: "Le produit « #{operation.product.name} » a été ajouté."
    else
      refuse(operation.product, new_product_path, operation.error_message)
    end
  end

  def edit
    render inertia: page_props.form(@product)
  end

  def update
    operation = Products::UpdateService.new(product: @product)
    if operation.run(params)
      redirect_to products_path, notice: "Le produit « #{@product.name} » a été mis à jour."
    else
      refuse(@product, edit_product_path(@product), operation.error_message)
    end
  end

  def destroy
    @product.soft_delete!(validate: false)
    redirect_to products_path, status: :see_other, notice: "Le produit « #{@product.name} » a été supprimé."
  end

  private

  def set_product
    @product = Product.find(params[:id])
  end

  def page_props = Settings::ProductProps.new(view: helpers)
end
