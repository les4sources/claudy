module Settings
  class ProductProps < BaseProps
    def index
      {
        products: Product.order(:name).map do |product|
          { id: product.id, name: product.name, url: view.edit_product_path(product),
            stock: product.stock, price_cents: product.price_cents }
        end,
        new_url: view.new_product_path
      }
    end

    def form(product)
      {
        product: { name: field(product.name), stock: field(product.stock), price_cents: product.price_cents,
                   description_html: rich_html(product.description) },
        editor: editor,
        **form_shell(product, index: view.products_path)
      }
    end
  end
end
