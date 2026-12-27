module Settings
  # Paramètres › Cuisine › Produits du buffet.
  class KitchenProductProps < BaseProps
    def index
      {
        products: KitchenProduct.ordered.map do |product|
          { id: product.id, name: product.name, note: product.note.presence, active: product.active,
            quantities: product.kinds.map { |kind| { kind: MealOrder.label_for(kind), quantity: product.quantity_label(kind) } },
            edit_url: view.edit_kitchen_product_path(product), url: view.kitchen_product_path(product) }
        end,
        urls: { index: view.kitchen_products_path, new: view.new_kitchen_product_path, settings: view.kitchen_settings_path }
      }
    end

    def form(product)
      {
        product: { name: field(product.name), unit: product.unit || KitchenProduct::UNITS.first, note: field(product.note),
                   position: field(product.position), active: product.active },
        units: choices(KitchenProduct::UNIT_LABELS),
        # Dans une liste, pas dans un objet : la clé (« buffet_vege ») changerait
        # de forme en route.
        quantities: KitchenProduct::KINDS.map do |kind|
          { kind: kind, label: MealOrder.label_for(kind), value: field(product.quantities[kind]).tr(".", ",") }
        end,
        **form_shell(product, index: view.kitchen_products_path)
      }
    end
  end
end
