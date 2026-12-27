module Shop
  # Les coordonnées bancaires des QR des carnets (epic #359, phase 3). Le dépôt
  # est public : l'IBAN de la fondation se règle ici, jamais dans le code.
  class SettingsController < InertiaController
    include SettingsReactScreen

    def show
      render inertia: ::Settings::ShopProps.new(view: helpers).to_h
    end

    def update
      settings = ShopSetting.current
      if settings.update(settings_params)
        redirect_to shop_settings_path, notice: "Réglages des carnets enregistrés."
      else
        refuse(settings, shop_settings_path)
      end
    end

    private

    def settings_params
      params.require(:shop_setting).permit(:iban, :bic, :beneficiary_name,
                                           :grocery_account_id, :bread_account_id, :craft_account_id)
    end
  end
end
