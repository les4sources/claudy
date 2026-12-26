module Catalog
  # Le catalogue du bar et du cellier (`finance/catalog/*`) : la liste, la fiche
  # d'un article avec ses paliers de prix, et le formulaire. Les montants partent
  # en centimes.
  class PageProps
    MARGIN_HINTS = {
      low: "Sous l'objectif minimum de #{CatalogPrice::MARGIN_MINIMUM} %",
      medium: "Entre #{CatalogPrice::MARGIN_MINIMUM} et #{CatalogPrice::MARGIN_COMFORT} %, pour un objectif de #{CatalogPrice::MARGIN_TARGET} %",
      good: "À partir de #{CatalogPrice::MARGIN_COMFORT} %, l'objectif est de #{CatalogPrice::MARGIN_TARGET} %"
    }.freeze

    def initialize(view:)
      @view = view
    end

    # Les articles inactifs vont dans une section à part, sous la liste : la vue
    # principale ne montre que ce qui se vend encore. Ils restent consultables
    # parce que les fiches passées les portent.
    def index(items, channel:, term:)
      active, inactive = items.partition(&:active?)
      {
        items: active.map { |item| item_props(item) },
        inactive_items: inactive.map { |item| item_props(item) },
        query: term.to_s,
        channels: { nil => "Tous" }.merge(CatalogItem::CHANNEL_LABELS).map do |value, label|
          { label: label, href: view.finance_catalog_index_path(channel: value, q: term), current: channel == value }
        end,
        urls: {
          new: view.new_finance_catalog_path(channel: channel), bar_sheet: view.finance_catalog_bar_sheet_path,
          member_list: view.finance_catalog_print_path(audience: "member", channel: channel),
          public_list: view.finance_catalog_print_path(audience: "public", channel: channel)
        }
      }
    end

    def show(item, prices:, suppliers:)
      current = item.current_price
      {
        item: item_props(item).merge(unit: item.unit_label, craft: item.craft?, supplier: current&.third_party&.name,
                                     consignor: consignor_props(item.consignor)),
        prices: prices.map { |price| price_props(item, price) },
        suppliers: suppliers.map { |supplier| { value: supplier.id.to_s, label: supplier.name } },
        # On rachète le plus souvent au même endroit : le fournisseur du palier
        # en vigueur est proposé.
        supplier_id: current&.third_party_id.to_s,
        today: Date.current.iso8601,
        margins: { member: BuildPrice.new(channel: item.channel).margin_percent, target: CatalogPrice::MARGIN_TARGET,
                   minimum: CatalogPrice::MARGIN_MINIMUM, comfort: CatalogPrice::MARGIN_COMFORT },
        urls: {
          index: view.finance_catalog_index_path(channel: item.channel), show: view.finance_catalog_path(item),
          edit: view.edit_finance_catalog_path(item), prices: view.finance_catalog_prices_path(item),
          suggest: view.finance_catalog_suggest_price_path(channel: item.channel), rates: view.rates_path
        }
      }
    end

    def form(item, consignors:)
      {
        item: { name: item.name.to_s, channel: item.channel, consignor_id: item.consignor_id.to_s, unit: item.unit,
                category: item.category.to_s, reference: item.reference.to_s, active: item.active? },
        title: item.name_was,
        channels: options(CatalogItem::CHANNEL_LABELS),
        units: options(CatalogItem::UNIT_LABELS),
        consignors: consignors.map { |consignor| { value: consignor.id.to_s, label: consignor.name } },
        craft_channel: CatalogItem::CRAFT_CHANNEL,
        urls: { index: view.finance_catalog_index_path, show: (view.finance_catalog_path(item) if item.persisted?) }
      }
    end

    private

    attr_reader :view

    def item_props(item)
      price = item.current_price
      {
        id: item.id, name: item.name, category: item.category.presence, channel: item.channel, channel_label: item.channel_label,
        consignor_name: item.consignor&.name, active: item.active?, period: (period(price) if price),
        **amounts(price), url: view.finance_catalog_path(item)
      }
    end

    def price_props(item, price)
      { id: price.id, period: period(price), current: price.current?, note: price.note.presence, supplier: price.third_party&.name,
        reference_cents: price.reference_price_cents, **amounts(price), url: view.finance_catalog_price_path(item, price) }
    end

    # Une marge sans prix d'achat ou sans prix public serait inventée : absente.
    def amounts(price)
      level = price&.margin_level
      { purchase_cents: price&.purchase_price_cents, member_cents: price&.member_price_cents, public_cents: price&.public_price_cents,
        margin: (level && { percent: price.margin_percent, level: level, hint: MARGIN_HINTS.fetch(level) }) }
    end

    def consignor_props(consignor)
      consignor && { name: consignor.name, commission: consignor.commission_percent, url: view.edit_consignor_path(consignor) }
    end

    def period(price)
      from = long_date(price.active_from)
      price.open_ended? ? "Depuis le #{from}" : "Du #{from} au #{long_date(price.active_until)}"
    end

    def options(labels) = labels.map { |value, label| { value: value, label: label.upcase_first } }
    def long_date(date) = I18n.l(date, format: "%-d %B %Y")
  end
end
