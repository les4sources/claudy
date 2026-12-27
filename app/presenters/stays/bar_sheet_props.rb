module Stays
  # La feuille de bar d'un groupe (`stay_bar_sheets/show`) : la photo de la
  # feuille rendue, et les articles du bar au prix public.
  class BarSheetProps
    def initialize(stay:, view:)
      @stay = stay
      @view = view
    end

    def to_h
      {
        stay: { id: stay.id, name: stay.decorate.display_name, dates: stay.decorate.date_range, url: view.stay_path(stay) },
        priced_on: view.l(price_date, format: "%-d %B %Y"),
        imposed: stay.price_overridden?,
        items: items.map { |item| row(item) },
        photos: stay.bar_sheet_photos.attachments.includes(:blob).order(:created_at).map { |photo| photo_row(photo) },
        urls: { index: view.stays_path, submit: view.stay_bar_sheet_path(stay), photos: view.photos_stay_bar_sheet_path(stay),
                catalog: (view.finance_catalog_index_path(channel: "bar") if view.section_readable?(:accounts)) }
      }
    end

    private

    attr_reader :stay, :view

    def price_date = @price_date ||= BarConsumption.price_date_for(stay)
    def lines = @lines ||= stay.bar_consumptions.includes(:catalog_item).index_by(&:catalog_item_id)

    # Les articles ACTIFS du bar, plus ceux que le séjour porte déjà : un article
    # retiré de la vente depuis reste lisible et corrigeable sur sa feuille.
    def items
      scope = BarConsumption.catalog_items
      scope = lines.any? ? scope.where(active: true).or(scope.where(id: lines.keys)) : scope.active
      scope.includes(:catalog_prices).order(Arel.sql("catalog_items.category NULLS LAST"), :name)
    end

    def row(item)
      line = lines[item.id]
      unit_cents = line ? line.unit_price_cents : BarConsumption.unit_price_for(item, on: price_date)
      { id: item.id, name: item.name, category: item.category.presence || "Sans catégorie", unit_cents: unit_cents, quantity: line&.quantity.to_s,
        member_price: unit_cents.present? && line.nil? && !BarConsumption.public_price?(item, on: price_date) }
    end

    # Sans variante : libvips n'est pas sur le serveur. L'original, borné par le CSS.
    def photo_row(photo)
      { id: photo.id, url: view.url_for(photo), name: photo.filename.to_s, added_on: view.l(photo.created_at.to_date, format: "%-d %B"),
        remove_url: view.photo_stay_bar_sheet_path(stay, photo_id: photo.id) }
    end
  end
end
