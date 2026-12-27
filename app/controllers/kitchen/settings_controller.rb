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

      redirect_to kitchen_settings_path, notice: "Les paramètres de la cuisine ont été enregistrés."
    end

    private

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
