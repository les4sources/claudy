module Finance
  # Socle de la section « Comptes » (issue #155), nommée « Finances » jusqu'au
  # 2026-09-20 : le mot désignait un domaine, pas ce qu'on vient y faire — lire
  # son compte. Pose `@finance_view`, qui allume l'entrée primaire et sa
  # sous-navigation, exactement comme `@settings_view` le fait pour Paramètres.
  class BaseController < ::BaseController
    access_section :accounts
    breadcrumb "Comptes", :finance_accounts_path, match: :exact

    private

    def set_presenters
      @finance_view = true
    end
  end
end
