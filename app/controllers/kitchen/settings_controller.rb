module Kitchen
  # Paramètres > Cuisine (epic #219, phase 2) : quelles familles sont proposées,
  # qui s'en charge par défaut, à partir de quel nombre de convives et de quel
  # délai on prévient. Un seul formulaire, une sauvegarde en bloc.
  class SettingsController < InertiaController
    include SettingsReactScreen

    FAMILY_FIELDS = %w[default_human_id max_people lead_days].freeze

    def show
      render inertia: ::Settings::KitchenProps.new(view: helpers).to_h
    end

    def update
      # Absente du formulaire (ancien onglet ouvert) = on n'y touche pas.
      cook = params.dig(:kitchen, :cook)
      errors = cook ? cook_errors(cook) : {}
      return redirect_to(kitchen_settings_path, inertia: { errors: errors }) if errors.any?

      Kitchen::Config.family_keys.each do |family|
        attrs = params.dig(:kitchen, family) || {}
        Setting.set("kitchen.#{family}.enabled", attrs[:enabled] == "1" ? "1" : "0")
        FAMILY_FIELDS.each do |field|
          Setting.set("kitchen.#{family}.#{field}", attrs[field].to_s.strip)
        end
      end
      Setting.set("kitchen.coordinator_email", params.dig(:kitchen, :coordinator_email).to_s.strip)
      # Absent du formulaire (ancien onglet ouvert) = on ne touche à rien.
      if params.dig(:kitchen, :public_food_offer)
        PublicFoodOffer.set_visible(params.dig(:kitchen, :public_food_offer) == "1")
      end
      Setting.set(Kitchen::Config::EXPENSE_ACCOUNTS_KEY, submitted_expense_account_ids.join(","))

      save_cook(cook) if cook

      redirect_to kitchen_settings_path, notice: "Les paramètres de la cuisine ont été enregistrés."
    end

    private

    # La part de la cuisine (`Kitchen::CookShare`). Une valeur illisible
    # retomberait en silence sur le défaut : on la refuse, sous son champ.
    def cook_errors(cook)
      errors = {}
      errors[:cook_percent] = "Un nombre entier de 0 à 100." unless percent?(cook[:percent])
      errors[:cook_vat_percent] = "Un nombre entier de 0 à 100." unless percent?(cook[:vat_percent])
      cook_consumables(cook).each do |kind, amount|
        errors["consumables_#{kind}"] = "Montant illisible (exemple : 1,50)." unless amount.match?(/\A\d+([.,]\d{1,2})?\z/)
      end
      errors
    end

    def percent?(value) = value.to_s.match?(/\A\d{1,3}\z/) && value.to_i <= 100

    def cook_consumables(cook)
      Kitchen::CookShare::DEFAULT_CONSUMABLES_CENTS.keys.index_with { |kind| cook.dig(:consumables, kind).to_s.strip }
    end

    def save_cook(cook)
      Setting.set(Kitchen::CookShare::PERCENT_KEY, cook[:percent])
      Setting.set(Kitchen::CookShare::VAT_KEY, cook[:vat_percent])
      cook_consumables(cook).each do |kind, amount|
        Setting.set(Kitchen::CookShare.consumables_key(kind), (BigDecimal(amount.tr(",", ".")) * 100).to_i)
      end
    end

    # On ne garde que des identifiants de charges actives réellement présentes
    # au plan comptable : le réglage sert de périmètre à un reporting, une valeur
    # fantaisiste s'y lirait comme un compte absent plutôt que comme une erreur.
    # Rien de coché = chaîne vide, et le réglage se vide sans erreur.
    def submitted_expense_account_ids
      submitted = Array(params.dig(:kitchen, :expense_account_ids)).compact_blank.map(&:to_i)
      return [] if submitted.empty?

      Kitchen::Config.selectable_expense_accounts.ids & submitted
    end
  end
end
