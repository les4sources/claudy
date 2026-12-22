# Ce que partagent les deux écrans de la TVA (déclarations, listing clients) :
# les structures assujetties, l'année, les onglets.
module VatScreen
  extend ActiveSupport::Concern

  included { before_action :set_vat_scope }

  private

  def set_vat_scope
    @entities = LegalEntity.actives.ordered.select { |e| e.vat_regime == "subject" }
    @entity = @entities.find { |e| e.id == params[:legal_entity_id].to_i } || @entities.first
    @year = params[:year].to_i.between?(2000, 2100) ? params[:year].to_i : Date.current.year
  end

  # `path` : l'adresse de l'écran pour une structure et une année.
  def vat_scope_props(&path)
    years = @entity ? FiscalYear.where(legal_entity_id: @entity.id).pluck(:starts_on).map(&:year) : []
    {
      entities: @entities.map { |e| { label: e.name, href: path.call(e.id, @year), current: e == @entity } },
      years: (years | [@year]).sort.map { |y| { label: y.to_s, href: path.call(@entity&.id, y), current: y == @year } },
      tabs: [
        { label: "Déclarations", href: finance_vat_returns_path(vat_params), current: controller_name == "vat_returns" },
        { label: "Listing clients", href: finance_vat_listing_path(vat_params), current: controller_name == "vat_listings" }
      ],
      entity_name: @entity&.name,
      settings_url: finance_legal_entities_path
    }
  end

  def vat_params = { legal_entity_id: @entity&.id, year: @year }.compact

  def operation_props(operation, locked: false)
    entry = operation.entry
    {
      id: entry.id,
      date_label: long_date(entry.entry_date),
      reference: entry.reference,
      label: entry.label,
      url: finance_journal_entry_path(entry),
      third_party: operation.third_party&.name,
      base_cents: operation.base_cents,
      vat_cents: operation.vat_cents,
      grids: operation.grids.to_h.keys.sort,
      needs: operation.needs,
      late: operation.late,
      out: operation.out?,
      nature: operation.nature,
      treatment: operation.treatment,
      choices: locked ? [] : operation.choices.map { |value, label| { value: value, label: label } }
    }
  end
end
