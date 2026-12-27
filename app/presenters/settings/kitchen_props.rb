module Settings
  # Paramètres › Cuisine : ce que Claudy propose en composant un séjour.
  class KitchenProps < BaseProps
    def to_h
      config = Kitchen::Config
      {
        families: config.families.map do |family|
          key = family[:key]
          { key: key, label: family[:label], hint: family[:hint], enabled: config.enabled?(key),
            default_human_id: field(config.default_human(key)&.id), max_people: field(config.max_people(key)),
            lead_days: field(config.lead_days(key)) }
        end,
        people: records(Human.order(:name)),
        coordinator_email: config.coordinator_email,
        public_food_offer: PublicFoodOffer.visible?,
        accounts: records(config.selectable_expense_accounts, :to_s),
        expense_account_ids: config.expense_account_ids.map(&:to_s),
        urls: { submit: view.kitchen_settings_path, products: view.kitchen_products_path }
      }
    end
  end
end
