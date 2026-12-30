# Les barres posées sous l'en-tête d'un écran : les onglets de sa section, puis,
# pour le Reporting, une seconde barre plus petite. `Shell::Props` les passe à
# la coquille React (`components/shell/Subnavs`), qui range ce qui ne tient pas
# dans « Plus ».
#
# Une barre : { id:, label:, entries: }. Une entrée est un lien
# ({ label:, path:, current:, count:, hint:, icon:, aside: }) ou un menu (les
# mêmes clés, avec `entries` au lieu de `path`). Avec `icon`, seul le
# pictogramme se voit ; `aside` pousse l'entrée au bout de la barre.
module SubnavHelper
  def interface_subnavs
    tabs = interface_section_tabs
    bars = []
    bars << subnav(interface_current_key, SECTION_LABELS.fetch(interface_current_key), tabs.map { |tab| tab.except(:icon) }) if tabs.any?
    bars << subnav(:projects, "Projets", projects_subnav) if @projects_view
    bars << subnav(:reports, "Reporting", reports_subnav) if @reports_view
    bars << subnav(:settings, "Paramètres", settings_subnav) if @settings_view && tabs.empty?
    bars << subnav(:finance, "Comptes", accounts_subnav) if @finance_view
    bars << subnav(:accounting, "Comptabilité", accounting_subnav) if @accounting_view
    bars << subnav(:organisation, "Cycles", organisation_subnav) if @organisation_view && tabs.empty?
    bars
  end

  private

  SECTION_LABELS = { home: "Accueil", situation: "Situation", map: "Carte" }.freeze
  private_constant :SECTION_LABELS

  def subnav(id, label, entries) = { id: id, label: label, entries: entries }

  def subnav_link(label, path, current, **rest) = { label: label, path: path, current: current ? true : false, **rest }

  def projects_subnav
    [
      subnav_link("Tableau de bord", dashboard_path, controller_name == "pages" && action_name == "dashboard"),
      # L'espace du membre (Michael 2026-12-09), pour qui a un membre rattaché à son compte.
      (subnav_link("Mes notes de frais", my_expense_reports_path, controller_name == "my_expense_reports") if current_user&.human_id.present?),
      subnav_link("Projets", projects_path, controller_name == "projects"),
      subnav_link("Actions", tasks_path, controller_name == "tasks")
    ].compact
  end

  # Les hébergements du Reporting, par identifiant.
  REPORT_LODGINGS = {
    1 => "La Chevêche", 2 => "La Hulotte", 3 => "Le Grand-Duc", 4 => "Espace tentes", 5 => "Espace camping-cars", 6 => "Tiny house"
  }.freeze
  private_constant :REPORT_LODGINGS

  def reports_subnav
    [
      subnav_link("Finances", reports_path, controller_name == "reports" && action_name == "index"),
      subnav_link("Cuisine", kitchen_reporting_path, controller_path == "kitchen/reporting"),
      subnav_link("Activités", activity_reports_path, controller_name == "reports" && action_name == "activities"),
      subnav_link("Porteurs", carrier_reports_path, controller_name == "carrier_reports"),
      subnav_link("Site web", site_stats_path, controller_name == "site_stats"),
      *REPORT_LODGINGS.map do |id, name|
        subnav_link(name, lodging_reports_path(id), controller_name == "reports" && action_name == "lodging" && @lodging&.id == id)
      end
    ]
  end

  # Le rôle Communication n'ouvre ici que les activités ; les
  # entités juridiques vont avec la Comptabilité (Michael 2026-10-30).
  def settings_subnav
    [
      ["Expériences", experiences_path, controller_name == "experiences", true],
      ["Cuisine", kitchen_settings_path, controller_path.start_with?("kitchen/"), section_readable?(:full)],
      ["Tarifs", rates_path, controller_name == "rates", section_readable?(:full)],
      ["Services", services_path, controller_name == "services", section_readable?(:full)],
      ["Hébergements", lodgings_path, controller_name == "lodgings", section_readable?(:full)],
      ["Espaces", spaces_path, controller_name == "spaces", section_readable?(:full)],
      ["Objets à louer", rental_items_path, controller_name == "rental_items", section_readable?(:full)],
      ["Produits", products_path, controller_path == "products", section_readable?(:full)],
      ["Pôles", teams_path, controller_name == "teams", section_readable?(:full)],
      ["Entités juridiques", finance_legal_entities_path, controller_path == "finance/legal_entities", section_readable?(:accounting)],
      ["Dépôt-vente", consignors_path, %w[consignors shop/settings shop/monthly_checks].include?(controller_path), section_readable?(:full)],
      ["Notifications", notification_settings_path, controller_name == "notification_settings", section_readable?(:full)],
      # « Rôles » = les rôles DU JOUR (veilleur…) ; « Accès » = ce que chaque
      # compte peut ouvrir. Sans rapport.
      ["Rôles", roles_path, controller_name == "roles", section_readable?(:full)],
      ["Accès", access_roles_path, controller_name == "access_roles", section_readable?(:full)],
      ["Équipe", humans_path, controller_name == "humans", section_readable?(:full)]
    ].filter_map { |label, path, current, allowed| subnav_link(label, path, current) if allowed }
  end

  # Ce qu'un sourcier ouvre au quotidien, et rien de la comptabilité générale.
  # « Comptes courants » et non « Comptes » : la section porte déjà ce nom.
  def accounts_subnav
    [
      subnav_link("Comptes courants", finance_accounts_path, %w[finance/accounts finance/households].include?(controller_path)),
      subnav_link("Catalogue", finance_catalog_index_path, controller_path.start_with?("finance/catalog")),
      subnav_link("Charges récurrentes", finance_recurring_charges_path, controller_path == "finance/recurring_charges"),
      subnav_link("Batch cooking", finance_batch_cooking_sessions_path, controller_path == "finance/batch_cooking_sessions"),
      subnav_link("Fiches papier", finance_paper_sheets_path, controller_path == "finance/paper_sheets"),
      subnav_link("Décomptes", finance_statements_path, controller_path == "finance/statements")
    ]
  end

  # Les files en entrées directes, le reste dans des menus ; le guide et les
  # réglages au bout, en pictogrammes. La composition vit dans `AccountingNavHelper`.
  def accounting_subnav
    return entity_accounting_subnav if entity_reading?

    guide_label, guide_path, = accounting_nav_guide
    guide = accounting_entry(guide_label, guide_path).merge(label: "Guide de la compta", icon: :guide, aside: true)
    menus = accounting_nav_groups.map do |label, id, entries|
      links = entries.map { |name, path, _| accounting_entry(name, path) }
      { id: id, label: label, entries: links, current: links.any? { |link| link[:current] }, count: accounting_nav_group_count(entries) }
    end
    settings = menus.pop.merge(label: "Réglages de la comptabilité", icon: :settings)

    accounting_nav_direct.map { |name, path, _| accounting_entry(name, path) } + menus + [guide, settings]
  end

  # Qui ne lit qu'une structure : ses seuls écrans, à plat, sans compteurs.
  def entity_accounting_subnav
    (accounting_nav_direct + accounting_nav_groups.flat_map(&:last)).filter_map do |label, path, _|
      subnav_link(label, path, label == accounting_nav_current_label, hint: accounting_nav_hint(label)) if entity_open_path(path)
    end
  end

  def accounting_entry(label, path)
    subnav_link(label, path, label == accounting_nav_current_label, count: accounting_nav_count(label), hint: accounting_nav_hint(label))
  end

  # « Tous les cycles » et non « Cycles », même raison. Les pôles se LISENT ici
  # et se règlent dans les Paramètres.
  def organisation_subnav
    [
      subnav_link("Vue d'ensemble", organisation_path, controller_name == "organisation" && action_name == "index"),
      subnav_link("Tous les cycles", cycles_path, controller_name == "cycles"),
      subnav_link("Pôles", organisation_teams_path, (controller_name == "organisation" && action_name == "teams") || controller_name == "teams"),
      *Human.cycle_active.roles_enabled.map do |human|
        subnav_link(human.name, organisation_member_path(human.id),
                    controller_name == "organisation" && action_name == "member" && params[:human_id] == human.id.to_s)
      end
    ]
  end
end
