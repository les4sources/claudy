module Settings
  class RentalItemProps < BaseProps
    def index
      {
        rental_items: RentalItem.order(:name).map do |item|
          { id: item.id, name: item.name, url: view.edit_rental_item_path(item), photo_url: photo(item),
            stock: item.stock, price_cents: item.price_cents }
        end,
        new_url: view.new_rental_item_path
      }
    end

    def form(item)
      {
        rental_item: { name: field(item.name), stock: field(item.stock), price_cents: item.price_cents,
                       photo_url: photo(item), description_html: rich_html(item.description) },
        editor: editor,
        **form_shell(item, index: view.rental_items_path)
      }
    end
  end
end
