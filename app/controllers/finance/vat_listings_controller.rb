module Finance
  # Comptabilité › Clôture › TVA › Listing clients (Michael, 2026-12-22) : ce
  # que le listing annuel des clients assujettis doit reprendre, à déposer dans
  # Intervat pour le 31 mars. Écran React
  # (`app/frontend/pages/finance/vat_listings/show.tsx`).
  class VatListingsController < InertiaController
    include AccountingReactScreen
    include VatScreen

    def show
      listing = (Accounting::Vat::CustomerListing.new(entity: @entity, year: @year) if @entity)
      rows = listing ? listing.rows : []
      listed = listing ? listing.listed : []

      render inertia: {
        guide: guide_props,
        **vat_scope_props { |entity_id, year| finance_vat_listing_path(legal_entity_id: entity_id, year: year) },
        year: @year,
        due_label: long_date(Date.new(@year + 1, 3, 31)),
        rows: rows.map do |row|
          { id: row.third_party&.id, name: row.third_party&.name || "(sans tiers)", vat_number: row.vat_number, base_cents: row.base_cents,
            vat_cents: row.vat_cents, state: row.state, state_label: Accounting::Vat::CustomerListing::STATES.fetch(row.state),
            details: { base: customer_detail(row, "base"), vat: customer_detail(row, "tva") } }
        end,
        listed: { count: listed.size, base_cents: listed.sum(&:base_cents), vat_cents: listed.sum(&:vat_cents) },
        pending_count: listing ? listing.pending.size : 0,
        exempt_url: finance_vat_listing_path,
        params: vat_params
      }
    end

    # Un client qui ne fait que des opérations exemptées (art. 44) sort du listing.
    def update
      party = ThirdParty.find(params[:third_party_id])
      exempt = ActiveModel::Type::Boolean.new.cast(params[:vat_exempt])
      party.update!(vat_exempt: exempt)
      redirect_to finance_vat_listing_path(vat_params),
                  notice: exempt ? "#{party.name} sort du listing." : "#{party.name} revient dans le listing."
    end

    private

    def customer_detail(row, part) = amount_detail("listing-tva", structure: @entity.id, annee: @year, client: row.third_party&.id || "aucun", part: part)
  end
end
