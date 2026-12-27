module Settings
  # Les coordonnées bancaires des QR des carnets de l'épicerie, et le compte de
  # produit de chaque carnet.
  class ShopProps < BaseProps
    def to_h
      settings = ShopSetting.current
      accounts = GeneralAccount.actives.in_class(7).ordered.to_a
      {
        settings: { beneficiary_name: field(settings.beneficiary_name), iban: settings.formatted_iban, bic: field(settings.bic) },
        notebooks: ShopSetting::NOTEBOOKS.map { |notebook| row(settings, notebook) },
        accounts: records(accounts, :to_s),
        bank_configured: settings.bank_configured?,
        urls: { submit: view.shop_settings_path, checks: view.shop_monthly_checks_path, consignors: view.consignors_path }
      }
    end

    private

    def row(settings, notebook)
      default_code = ShopSetting::DEFAULT_ACCOUNT_CODES.fetch(notebook)
      {
        param: "#{notebook}_account_id", label: "Carnet #{ShopSetting::NOTEBOOK_LABELS.fetch(notebook)}",
        account_id: field(settings.public_send(:"#{notebook}_account_id")), default_code: default_code,
        used: settings.revenue_account(notebook)&.to_s
      }
    end
  end
end
