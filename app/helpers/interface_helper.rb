# Nouvelle interface (redesign, Michael 2026-10-24) : la barre latérale, la
# barre du haut et les onglets du téléphone lisent TOUS la même liste,
# `interface_nav_groups`. Une entrée ajoutée ici apparaît partout, avec le même
# droit d'accès que l'ancienne barre.
module InterfaceHelper
  # Pictogrammes au trait (famille Lucide), dessinés en `currentColor`.
  ICONS = {
    sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"/>',
    calendar: '<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/>',
    bed: '<path d="M2 4v16M2 17h20M2 12h18a2 2 0 0 1 2 2v6"/><rect x="4.5" y="7.5" width="6.5" height="4.5" rx="1.5"/>',
    chef: '<path d="M17 21a1 1 0 0 0 1-1v-5.35c0-.457.316-.844.727-1.041a4 4 0 0 0-2.134-7.589 5 5 0 0 0-9.186 0 4 4 0 0 0-2.134 7.588c.411.198.727.585.727 1.041V20a1 1 0 0 0 1 1Z"/><path d="M6 17h12"/>',
    utensils: '<path d="M3 2v7c0 1.1.9 2 2 2h4a2 2 0 0 0 2-2V2M7 2v20M21 15V2a5 5 0 0 0-5 5v6c0 1.1.9 2 2 2h3Zm0 0v7"/>',
    van: '<path d="M2 16V7a1 1 0 0 1 1-1h11v4h4l3 3v3h-2M15 16H9M5 16H2"/><circle cx="7" cy="17" r="2"/><circle cx="17" cy="17" r="2"/>',
    compass: '<circle cx="12" cy="12" r="10"/><path d="m16.24 7.76-2.12 6.36-6.36 2.12 2.12-6.36z"/>',
    brief: '<path d="M16 20V4a2 2 0 0 0-2-2h-4a2 2 0 0 0-2 2v16"/><rect x="2" y="6" width="20" height="14" rx="2"/>',
    gift: '<rect x="3" y="8" width="18" height="4" rx="1"/><path d="M12 8v13M19 12v7a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-7M7.5 8a2.5 2.5 0 0 1 0-5C10 3 12 8 12 8s2-5 4.5-5a2.5 2.5 0 0 1 0 5"/>',
    cycle: '<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 9h18"/><path d="M8.2 15a3.9 3.9 0 0 1 7-1.9M15.8 16a3.9 3.9 0 0 1-7 1.9"/><path d="M15.5 11.3v2h-2M8.5 19.7v-2h2"/>',
    users: '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75"/>',
    folder: '<path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/>',
    guide: '<path d="M2 3h6a4 4 0 0 1 4 4v14a3 3 0 0 0-3-3H2z"/><path d="M22 3h-6a4 4 0 0 0-4 4v14a3 3 0 0 1 3-3h7z"/>',
    external: '<path d="M15 3h6v6"/><path d="M10 14 21 3"/><path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/>',
    map: '<path d="M14.106 5.553a2 2 0 0 0 1.788 0l3.659-1.83A1 1 0 0 1 21 4.619v12.764a1 1 0 0 1-.553.894l-4.553 2.277a2 2 0 0 1-1.788 0l-4.212-2.106a2 2 0 0 0-1.788 0l-3.659 1.83A1 1 0 0 1 3 19.381V6.618a1 1 0 0 1 .553-.894l4.553-2.277a2 2 0 0 1 1.788 0z"/><path d="M15 5.764v15M9 3.236v15"/>',
    chart: '<path d="M3 3v18h18"/><path d="m19 9-5 5-4-4-3 3"/>',
    wallet: '<path d="M19 7V4a1 1 0 0 0-1-1H5a2 2 0 0 0 0 4h15a1 1 0 0 1 1 1v4h-3a2 2 0 0 0 0 4h3a1 1 0 0 0 1-1v-2a1 1 0 0 0-1-1"/><path d="M3 5v14a2 2 0 0 0 2 2h15a1 1 0 0 0 1-1v-4"/>',
    book: '<path d="M4 19.5v-15A2.5 2.5 0 0 1 6.5 2H20v20H6.5a2.5 2.5 0 0 1 0-5H20"/>',
    receipt: '<path d="M4 2v20l2-1 2 1 2-1 2 1 2-1 2 1 2-1 2 1V2l-2 1-2-1-2 1-2-1-2 1-2-1-2 1Z"/><path d="M16 8h-6a2 2 0 1 0 0 4h4a2 2 0 1 1 0 4H8M12 17.5v-11"/>',
    home: '<path d="m3 9 9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><path d="M9 22v-6a3 3 0 0 1 6 0v6"/>',
    clock: '<circle cx="12" cy="12" r="10"/><path d="M12 6v6l4 2"/>',
    settings: '<path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/>',
    sliders: '<path d="M21 4h-7M10 4H3M21 12h-9M8 12H3M21 20h-5M12 20H3M14 2v4M8 10v4M16 18v4"/>',
    grid: '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/>',
    x: '<path d="M18 6 6 18M6 6l12 12"/>',
    check: '<path d="M20 6 9 17l-5-5"/>',
    right: '<path d="m9 18 6-6-6-6"/>',
    left: '<path d="m15 18-6-6 6-6"/>',
    up: '<path d="m18 15-6-6-6 6"/>',
    down: '<path d="m6 9 6 6 6-6"/>',
    tent: '<path d="M3.5 21 14 3M20.5 21 10 3M15.5 21 12 15l-3.5 6M2 21h20"/>',
    plus: '<path d="M5 12h14M12 5v14"/>',
    in: '<path d="M15 3h4a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-4M10 17l5-5-5-5M15 12H3"/>',
    out: '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>',
    room: '<path d="M2 3h20M21 3v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V3M7 21l5-5 5 5"/>',
    star: '<path d="M12 2l3.09 6.26L22 9.27l-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01z"/>',
    moon: '<path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/>',
    phone: '<path d="M22 16.92v3a2 2 0 0 1-2.18 2 19.79 19.79 0 0 1-8.63-3.07 19.5 19.5 0 0 1-6-6 19.79 19.79 0 0 1-3.07-8.67A2 2 0 0 1 4.11 2h3a2 2 0 0 1 2 1.72c.13.96.36 1.9.7 2.81a2 2 0 0 1-.45 2.11L8.09 9.91a16 16 0 0 0 6 6l1.27-1.27a2 2 0 0 1 2.11-.45c.91.34 1.85.57 2.81.7A2 2 0 0 1 22 16.92z"/>',
    logout: '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>',
    swap: '<path d="m16 3 4 4-4 4M20 7H4M8 21l-4-4 4-4M4 17h16"/>',
    bell: '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.94 1.94 0 0 0 3.4 0"/>',
    fold: '<rect x="3" y="3" width="18" height="18" rx="2"/><path d="M9 3v18M16 15l-3-3 3-3"/>',
    unfold: '<rect x="3" y="3" width="18" height="18" rx="2"/><path d="M9 3v18M14 9l3 3-3 3"/>',
    copy: '<rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15H4a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h10a1 1 0 0 1 1 1v1"/>',
    mail: '<rect x="2" y="4" width="20" height="16" rx="2"/><path d="m22 7-10 6L2 7"/>',
    dots: '<circle cx="5" cy="12" r="1.2"/><circle cx="12" cy="12" r="1.2"/><circle cx="19" cy="12" r="1.2"/>',
    linen: '<path d="M2 6h20"/><path d="M4 6v13c2.7-1.7 5.3-1.7 8 0s5.3 1.7 8 0V6"/><path d="M8 4v4M16 4v4"/>',
    pencil: '<path d="M12 20h9"/><path d="M16.5 3.5a2.12 2.12 0 0 1 3 3L7 19l-4 1 1-4Z"/>',
    chat: '<path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/>',
    trash: '<path d="M3 6h18M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/>',
    list: '<path d="m3 17 2 2 4-4M3 7l2 2 4-4M13 6h8M13 12h8M13 18h8"/>',
    files: '<path d="M20 7h-3a2 2 0 0 1-2-2V2"/><path d="M9 18a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h7l4 4v10a2 2 0 0 1-2 2Z"/><path d="M3 7.6v12.8A1.6 1.6 0 0 0 4.6 22h9.8"/>',
    upload: '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><path d="m17 8-5-5-5 5"/><path d="M12 3v12"/>',
    download: '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><path d="m7 10 5 5 5-5"/><path d="M12 15V3"/>',
    folder_plus: '<path d="M12 10v6M9 13h6"/><path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/>',
    folder_move: '<path d="M2 9V5a2 2 0 0 1 2-2h3.9a2 2 0 0 1 1.69.9l.81 1.2a2 2 0 0 0 1.67.9H20a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2v-1"/><path d="M2 13h10"/><path d="m9 16 3-3-3-3"/>',
    archive: '<path d="M21 8v13H3V8M1 3h22v5H1zM10 12h4"/>',
    next: '<path d="M3 5v14M7 12h14M15 6l6 6-6 6"/>',
    undo: '<path d="M9 14 4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11"/>',
    search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
    offline: '<path d="M12 20h.01M8.5 16.43a5 5 0 0 1 7 0M5 12.86a10 10 0 0 1 5.17-2.69M19 12.86a10 10 0 0 0-2.01-1.52M2 8.82a15 15 0 0 1 4.17-2.65M10.66 5c4.01-.36 8.14.9 11.34 3.76M2 2l20 20"/>'
  }.freeze

  # Statut d'un séjour, d'une demande… : une FORME et un mot, la couleur ne fait
  # que confirmer (pointillé = en attente, demi-plein = pré-confirmé, plein coché
  # = confirmé, barré = annulé, triangle = à faire, carré = refusé).
  STATUS_SHAPES = {
    wait: '<circle cx="6" cy="6" r="4.5" fill="none" stroke="currentColor" stroke-width="1.6" stroke-dasharray="2.2 1.6"/>',
    pre: '<circle cx="6" cy="6" r="4.5" fill="none" stroke="currentColor" stroke-width="1.6"/><path d="M6 1.5a4.5 4.5 0 0 1 0 9z" fill="currentColor"/>',
    ok: '<circle cx="6" cy="6" r="5.5" fill="currentColor"/><path d="M3.6 6.2l1.6 1.6 3.2-3.4" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>',
    off: '<circle cx="6" cy="6" r="4.5" fill="none" stroke="currentColor" stroke-width="1.6"/><path d="M3 9 9 3" stroke="currentColor" stroke-width="1.6"/>',
    todo: '<path d="M6 1 11 10H1z" fill="currentColor"/><path d="M6 4.5v2.5" stroke="#fcf4cc" stroke-width="1.4" stroke-linecap="round"/><circle cx="6" cy="8.6" r=".8" fill="#fcf4cc"/>',
    no: '<rect x="1" y="1" width="10" height="10" rx="2.5" fill="currentColor"/><path d="M4 4l4 4M8 4 4 8" stroke="#fbe6e2" stroke-width="1.5" stroke-linecap="round"/>'
  }.freeze

  # Sans Warden (previews Lookbook, rendus hors requête), pas de compte : on reste
  # dans l'ancienne interface.
  def new_interface?
    return false if request.nil? || request.env["warden"].nil?
    # Un écran React n'existe que dans la nouvelle interface (2026-12-15) : il
    # s'affiche dans sa coquille, quel que soit le choix de la personne.
    return true if respond_to?(:inertia_rendering?) && inertia_rendering?

    current_user&.new_interface? || false
  end

  # La porte d'entrée de la nouvelle interface : « Aujourd'hui » pour qui voit
  # l'agenda, sinon la première page que son rôle ouvre.
  def today_or_home_path
    section_readable?(:calendar) ? today_path : (access_home_path || dashboard_path)
  end

  # L'infobulle d'une entrée : son nom, et ce qui l'attend.
  def ui_nav_tip(entry)
    [entry[:label], ("#{entry[:count]} à traiter" if entry[:count])].compact.join(" · ")
  end

  def ui_icon(name, size: 20, css: nil)
    content_tag(:svg, ICONS.fetch(name.to_sym).html_safe,
                class: ["ui-ico", css].compact.join(" "), width: size, height: size, viewBox: "0 0 24 24",
                fill: "none", stroke: "currentColor", "stroke-width": 1.75, "stroke-linecap": "round",
                "stroke-linejoin": "round", "aria-hidden": "true")
  end

  def ui_status(kind, label)
    content_tag(:span, class: "ui-st ui-st-#{kind}") do
      content_tag(:svg, STATUS_SHAPES.fetch(kind.to_sym).html_safe, viewBox: "0 0 12 12", "aria-hidden": "true") + label
    end
  end

  # Avatar en ARCHE, la forme du logo des 4 Sources : la photo de la fiche
  # humain quand il y en a une (`Human#photo`, comme le Guide et les
  # commentaires), sinon les initiales sur une teinte du DS.
  def ui_avatar(name, tone: nil, small: false, human: nil)
    classes = "ui-av#{' ui-av-s' if small}"
    if human.respond_to?(:photo?) && human.photo?
      return image_tag(human.photo_url(:thumb), alt: "", class: "#{classes} ui-av-photo", "aria-hidden": "true")
    end

    initials = name.to_s.split(/[\s-]+/).first(2).map { |part| part[0] }.join.upcase.presence || "?"
    tone ||= %w[o g b y sand][name.to_s.sum % 5]
    content_tag(:span, initials, class: "#{classes} ui-av-#{tone}", "aria-hidden": "true")
  end

  # Une pile d'avatars qui se chevauchent (projets, actions) : les `max`
  # premiers, puis « +N ». Les noms sont lus par les lecteurs d'écran.
  def ui_avatar_stack(humans, max: 4, small: false)
    humans = humans.to_a
    return "".html_safe if humans.empty?

    shown = humans.first(max)
    content_tag(:span, class: "ui-avs#{' ui-avs-s' if small}") do
      safe_join(shown.map { |human| ui_avatar(human.name, human: human, small: small) }) +
        (humans.size > max ? content_tag(:span, "+#{humans.size - max}", class: "ui-av ui-av-more#{' ui-av-s' if small}", "aria-hidden": "true") : "".html_safe) +
        content_tag(:span, humans.map(&:name).to_sentence, class: "ui-sr")
    end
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
  # revient le 2026-12-22, quand l'ancienne interface est coupée.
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
        # La carte du domaine revient dans la barre (Michael 2026-12-22) : une
        # seule interface, la carte interne n'a plus d'autre porte d'entrée.
        nav_entry(:map, "Carte", :map, map_path, section_readable?(:map)),
        nav_entry(:guide, "Guide", :guide, guide_root_path, guide_readable?),
        nav_entry(:documents, "Documents", :files, documents_path, section_readable?(:documents))
      ]],
      ["Argent", [
        section_entry(:situation, "Situation", :chart),
        nav_entry(:accounting, "Comptabilité", :book, finance_accounting_path, section_readable?(:accounting))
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
          ["Situation financière", finance_situation_path, :chart, section_readable?(:situation), @situation_view.present?],
          ["Facturation", invoicing_path, :receipt, section_readable?(:full), controller_name == "invoicing"],
          ["Paiements", payments_path, :wallet, section_readable?(:full), controller_name == "payments"]
        ]
      when :map
        [
          ["Carte", map_path, :map, false],
          ["Carnet", map_carnet_path, :book, controller_name == "map_tasks"],
          ["Récoltes", map_recoltes_path, :calendar, controller_name == "harvest_calendar"],
          ["Plantes", map_plantes_path, :list, controller_name == "plants"],
          ["Espèces", map_especes_path, :folder, controller_name == "plant_species"],
          ["Biodiversité", map_biodiversite_path, :search, controller_name == "map_observations"],
          ["Relief 3D", map_relief_path, :external, false]
        ].map { |label, path, icon, current| [label, path, icon, section_readable?(:map), current] }
      else []
      end
    tabs.filter_map do |label, path, icon, allowed, current|
      { label: label, path: path, icon: icon, current: current } if allowed
    end
  end

  # Les onglets de l'écran courant, s'il appartient à une section à onglets.
  def interface_section_tabs
    # La carte et le relief prennent tout l'écran : seules leurs pages annexes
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

  def interface_tabs
    entries = interface_nav_groups.flat_map(&:last)
    TAB_KEYS.filter_map { |key| entries.find { |entry| entry[:key] == key } }
  end

  def interface_more_entries
    (interface_nav_groups.flat_map(&:last) + interface_nav_footer).reject { |entry| TAB_KEYS.include?(entry[:key]) }
  end

  def interface_current?(key)
    interface_current_key == key
  end

  # L'écran où l'on se trouve, en clé de navigation. Les drapeaux `@*_view`
  # sont ceux que pose déjà chaque contrôleur pour l'ancienne barre. Facturation
  # et Paiements portent `@home_view` (ancienne barre) mais vivent sous
  # « Situation » ; la Ligne de garde porte `@organisation_view` mais vit sous
  # « Accueil » : on les teste AVANT ces drapeaux.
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
