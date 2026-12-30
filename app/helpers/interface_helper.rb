# La navigation (redesign, Michael 2026-10-24) : la barre latérale, la barre du
# haut et les onglets du téléphone lisent TOUS la même liste,
# `interface_nav_groups`, que `Shell::Props` donne à la coquille React. Une entrée
# ajoutée ici apparaît partout, bornée par les droits du compte. `icon:` est un
# nom de `components/ui/glyphs.ts`.
module InterfaceHelper
  # La porte d'entrée : « Aujourd'hui » pour qui voit l'agenda, sinon la
  # première page que son rôle ouvre.
  def today_or_home_path
    section_readable?(:calendar) ? today_path : (access_home_path || dashboard_path)
  end

  # « 12 nov. » cette année, « 12 nov. 2027 » sinon.
  def ui_short_date(date)
    l(date, format: date.year == Date.current.year ? "%-d %b" : "%-d %b %Y")
  end

  # Groupes de la barre latérale : [libellé, [entrées]] ; un libellé nil = des
  # entrées seules, sans titre. Une entrée : { key:, label:, icon:, path:,
  # count: }. Seules les entrées que le compte peut ouvrir sont gardées ; un
  # groupe vide disparaît.
  # Réorganisée le 2026-11-29 (Michael) : « Accueil » et « Situation »
  # regroupent leurs écrans en ONGLETS sur la page (`interface_section_tabs`)
  # au lieu d'une entrée chacun ; « Carte du domaine » et « Mon tableau de
  # bord » quittent la barre (toujours ouverts par leur adresse). La carte y
  # revient le 2026-12-22.
  def interface_nav_groups
    @interface_nav_groups ||= [
      [nil, [
        nav_entry(:today, "Aujourd’hui", :sun, today_path, section_readable?(:calendar)),
        section_entry(:home, "Accueil", :home, count: -> { interface_home_count })
      ]],
      ["Sourciers", [
        nav_entry(:sourciers_agenda, "Agenda", :calendar, sourciers_agenda_path, section_readable?(:calendar)),
        nav_entry(:cycles, "Cycles", :cycle, organisation_path, section_readable?(:full)),
        nav_entry(:gatherings, "Rassemblements", :users, gatherings_path, section_readable?(:full)),
        nav_entry(:projects, "Projets", :folder, projects_path, section_readable?(:full)),
        nav_entry(:accounts, "Comptes", :wallet, finance_accounts_path, section_readable?(:accounts))
      ]],
      [nil, [
        # Le Guide avant la carte (Michael 2026-12-30).
        nav_entry(:guide, "Guide", :guide, guide_root_path, guide_readable?),
        # La carte du domaine revient dans la barre (Michael 2026-12-22) : une
        # seule interface, la carte interne n'a plus d'autre porte d'entrée.
        nav_entry(:map, "Carte", :map, map_path, section_readable?(:map)),
        nav_entry(:documents, "Documents", :files, documents_path, section_readable?(:documents)),
        # Sortis de Paramètres (Michael 2026-12-30), pour les Sourciers et la Communication.
        nav_entry(:events, "Événements", :ticket, events_path, section_readable?(:events))
      ]],
      ["Argent", [
        section_entry(:situation, "Situation", :chart),
        nav_entry(:accounting, "Comptabilité", :book, finance_accounting_path, section_readable?(:accounting)),
        (nav_entry(:accounting, "Comptabilité", :book, finance_journals_path, section_readable?(:entity_accounting)) unless section_readable?(:accounting))
      ]]
    ].map { |label, entries| [label, entries.compact] }.reject { |_, entries| entries.empty? }
  end

  # Pied de la barre latérale : les consultations ponctuelles.
  def interface_nav_footer
    [
      nav_entry(:activity, "Activité récente", :clock, recent_activity_path, section_readable?(:full)),
      nav_entry(:settings, "Paramètres", :sliders, experiences_path, section_readable?(:full) || section_readable?(:events))
    ].compact
  end

  # Les onglets d'une section, dans l'ordre où la page les montre :
  # { label:, path:, icon:, current: }. Seuls ceux que le compte peut ouvrir.
  def interface_tabs_for(section)
    tabs =
      case section
      when :home
        [
          ["Agenda", root_path, :calendar, section_readable?(:calendar), controller_name == "pages" && action_name == "calendar"],
          ["Séjours", stays_path, :bed, section_readable?(:full), controller_name.start_with?("stay") || controller_name == "event_settlements"],
          ["Activités", experience_bookings_path, :compass, section_readable?(:events), controller_name == "experience_bookings"],
          ["Cuisine", kitchen_orders_path, :chef, section_readable?(:full), controller_path == "kitchen/orders"],
          ["Coworking", coworking_packs_path, :brief, section_readable?(:full), controller_name.start_with?("coworking")],
          ["Bons cadeaux", gift_vouchers_path, :gift, section_readable?(:full), controller_name == "gift_vouchers"],
          ["Clients", customers_path, :users, section_readable?(:full), controller_name == "customers"],
          ["Ligne de garde", on_call_path, :phone, section_readable?(:full), controller_name == "on_call"],
          ["Reporting", reports_path, :chart, section_readable?(:full), @reports_view.present? || controller_name == "site_stats" || controller_path == "kitchen/reporting"]
        ]
      when :situation
        [
          ["Situation financière", finance_situation_path, :chart, section_readable?(:situation), @situation_view == :overview],
          ["Coût de la TVA", finance_situation_vat_cost_path, :receipt, section_readable?(:situation), @situation_view == :vat_cost],
          ["Facturation", invoicing_path, :receipt, section_readable?(:full), controller_name == "invoicing"],
          ["Paiements", payments_path, :wallet, section_readable?(:full), controller_name == "payments"]
        ]
      when :map
        [
          ["Carte", map_path, :map, false],
          ["Carnet", map_carnet_path, :book, controller_name == "map_tasks"],
          ["Biodiversité", map_biodiversite_path, :search, controller_name == "map_observations"]
        ].map { |label, path, icon, current| [label, path, icon, section_readable?(:map), current] }
      else []
      end
    tabs.filter_map do |label, path, icon, allowed, current|
      { label: label, path: path, icon: icon, current: current } if allowed
    end
  end

  # Les onglets de l'écran courant, s'il appartient à une section à onglets.
  def interface_section_tabs
    # La carte prend tout l'écran : seules ses pages annexes
    # ont des onglets.
    return [] if @map_view

    %i[home situation map].include?(interface_current_key) ? interface_tabs_for(interface_current_key) : []
  end

  # Ce qui attend une réponse sous « Accueil » : séjours, cuisine, activités.
  def interface_home_count
    total = 0
    total += Stay.where(status: "pending").where("departure_date IS NULL OR departure_date >= ?", Date.current).count if section_readable?(:full)
    total += MealOrder.pending_validation.upcoming.count if section_readable?(:full)
    total += ExperienceBooking.pending.with_visible_stay.count if section_readable?(:events)
    total
  end

  # Les quatre onglets du téléphone ; tout le reste passe dans « Plus ».
  TAB_KEYS = %i[today home cycles guide].freeze

  def interface_current?(key)
    interface_current_key == key
  end

  # La carte prend toute la place à droite de la barre latérale,
  # sans marge ni pied de page.
  def interface_full_screen? = @map_view ? true : false

  # L'écran où l'on se trouve, en clé de navigation. Les drapeaux `@*_view`
  # sont posés par chaque contrôleur. Facturation et Paiements portent
  # `@home_view` mais vivent sous « Situation » ; la Ligne de garde porte
  # `@organisation_view` mais vit sous « Accueil » : on les teste AVANT ces
  # drapeaux.
  def interface_current_key
    @interface_current_key ||=
      if controller_name == "pages" && action_name == "today" then :today
      elsif controller_name == "pages" && action_name == "calendar" then :home
      elsif controller_name == "pages" && action_name == "dashboard" then :projects
      elsif controller_name == "sourciers_agenda" then :sourciers_agenda
      elsif action_name == "recent_activity" then :activity
      elsif %w[invoicing payments].include?(controller_name) || @situation_view then :situation
      elsif controller_path.start_with?("kitchen/orders", "kitchen/reporting") then :home
      elsif controller_name.start_with?("coworking") || controller_name == "gift_vouchers" then :home
      elsif %w[experience_bookings on_call].include?(controller_name) then :home
      elsif %w[gatherings gathering_categories].include?(controller_name) then :gatherings
      elsif %w[projects tasks bundles].include?(controller_name) then :projects
      elsif @map_view || @map_pages_view then :map
      elsif controller_path.start_with?("guide/") then :guide
      elsif controller_path.start_with?("documents/") then :documents
      elsif @events_view then :events
      elsif @accounting_view then :accounting
      elsif @finance_view then :accounts
      elsif @organisation_view then :cycles
      elsif @settings_view then :settings
      elsif @home_view then :home
      end
  end

  # Le titre de la barre du haut (téléphone) : l'onglet courant s'il y en a
  # un, sinon l'entrée de la barre latérale.
  def interface_page_title
    tab = interface_section_tabs.find { |t| t[:current] }
    return tab[:label] if tab

    entry = (interface_nav_groups.flat_map(&:last) + interface_nav_footer).find { |e| e[:key] == interface_current_key }
    entry ? entry[:label] : "Claudy"
  end

  private

  def nav_entry(key, label, icon, path, allowed, count: nil)
    return nil unless allowed

    value = count&.call.to_i
    { key: key, label: label, icon: icon, path: path, count: value.to_i.positive? ? value : nil }
  end

  # Une entrée qui ouvre une section à onglets : visible dès qu'un onglet
  # l'est, elle mène au premier que le compte peut ouvrir.
  def section_entry(key, label, icon, count: nil)
    first = interface_tabs_for(key).first
    nav_entry(key, label, icon, first[:path], true, count: count) if first
  end
end
