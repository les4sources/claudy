module Kitchen
  # Produits du buffet (epic #219, phase 6) : ce que `Kitchen::ShoppingList`
  # lit pour calculer une liste de courses. Ce sont des réglages, comme les
  # tarifs — suppression réelle, jamais de soft-deletion.
  class ProductsController < InertiaController
    include SettingsReactScreen

    before_action :set_product, only: [:edit, :update, :destroy]

    def index
      render inertia: page_props.index
    end

    def new
      render inertia: page_props.form(KitchenProduct.new(active: true))
    end

    def create
      @product = KitchenProduct.new(product_params)

      if @product.save
        redirect_to kitchen_products_path, notice: "Le produit « #{@product.name} » a été créé."
      else
        refuse(@product, new_kitchen_product_path)
      end
    end

    def edit
      render inertia: page_props.form(@product)
    end

    def update
      if @product.update(product_params)
        redirect_to kitchen_products_path, notice: "Le produit a été mis à jour."
      else
        refuse(@product, edit_kitchen_product_path(@product))
      end
    end

    def destroy
      name = @product.name
      @product.destroy
      redirect_to kitchen_products_path, status: :see_other, notice: "Le produit « #{name} » a été supprimé."
    end

    private

    def set_product
      @product = KitchenProduct.find(params[:id])
    end

    def page_props = ::Settings::KitchenProductProps.new(view: helpers)

    def product_params
      params.require(:kitchen_product)
            .permit(:name, :unit, :note, :position, :active, quantities: KitchenProduct::KINDS)
    end
  end
end
