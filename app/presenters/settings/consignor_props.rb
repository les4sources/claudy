module Settings
  # Paramètres › Dépôt-vente : le carnet des artisans.
  class ConsignorProps < BaseProps
    def index
      {
        consignors: Consignor.ordered.map { |consignor| row(consignor) },
        # Les feuilles s'impriment : elles s'ouvrent dans un autre onglet.
        sheets: [
          { label: "Feuille Épicerie", url: view.shop_grocery_sheet_path },
          { label: "Feuille Boulangerie", url: view.shop_bread_sheet_path },
          { label: "Prix de l'épicerie (public)", url: view.shop_grocery_prices_sheet_path },
          { label: "Prix de l'épicerie (habitants)", url: view.shop_grocery_prices_sheet_path(audience: "member") }
        ],
        urls: { new: view.new_consignor_path, bank: view.shop_settings_path, checks: view.shop_monthly_checks_path }
      }
    end

    def form(consignor)
      humans = Human.order(:name).to_a | [consignor.human].compact
      {
        consignor: {
          name: field(consignor.name), email: field(consignor.email), human_id: field(consignor.human_id),
          portal_enabled: consignor.portal_enabled, commission_percent: field(consignor.commission_percent),
          settlement_mode: consignor.settlement_mode, iban: field(consignor.iban),
          starts_on: field(consignor.starts_on), ends_on: field(consignor.ends_on),
          active: consignor.active, notes: field(consignor.notes)
        },
        # Choisir un membre pré-remplit son nom et son email.
        humans: humans.map { |human| { value: human.id.to_s, label: human.name, email: human.email.to_s } },
        modes: choices(Consignor::SETTLEMENT_MODE_LABELS),
        **form_shell(consignor, index: view.consignors_path)
      }
    end

    private

    def row(consignor)
      {
        id: consignor.id, name: consignor.name, email: consignor.email.presence,
        settlement: consignor.settlement_mode_label, iban: (consignor.iban_masked if consignor.paid_by_transfer?),
        commission: "#{consignor.commission_percent} %", contract: contract(consignor),
        active: consignor.active, portal: consignor.portal_enabled?,
        urls: { edit: view.edit_consignor_path(consignor), sheet: view.sheet_consignor_path(consignor),
                toggle: consignor.active ? view.deactivate_consignor_path(consignor) : view.reactivate_consignor_path(consignor) }
      }
    end

    # « depuis le 1 septembre 2026, jusqu'au 31 décembre 2026 ».
    def contract(consignor)
      [("depuis le #{long_date(consignor.starts_on)}" if consignor.starts_on),
       ("jusqu'au #{long_date(consignor.ends_on)}" if consignor.ends_on)].compact.join(", ").presence
    end
  end
end
