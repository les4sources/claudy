# frozen_string_literal: true

module Agenda
  # Les données de l'agenda du Pôle Accueil en React
  # (app/frontend/pages/pages/calendar.tsx). `Agenda::Month` range les bandes,
  # `Agenda::Day` lit une journée ; ici on met en mots, on met en adresses et on
  # retire ce que le rôle n'ouvre pas. AUCUN MONTANT (tous rôles agenda).
  #
  # Les valeurs lourdes ne se calculent que si la page les demande : choisir un
  # jour laisse la grille où elle est (visite partielle Inertia, `except`).
  class PageProps
    ENTRY_LABELS = { arrival: "Arrivée", departure: "Départ", day: "Journée", internal: "Sur place",
                     event: "Événement", activity: "Activité" }.freeze

    # Les rubriques du tiroir, dans l'ordre, et ce qu'elles rassemblent.
    PANEL_GROUPS = { "Arrivées" => %i[arrival day], "Départs" => %i[departure], "Sur place" => %i[internal],
                     "Activités" => %i[activity], "Événements" => %i[event] }.freeze

    # `day_for` : date → `Agenda::Day` ; `opened` : l'adresse nomme un jour, le
    # tiroir s'ouvre d'office.
    def initialize(agenda:, airbnb:, selected:, day_for:, view:, opened:, merge:)
      @agenda = agenda
      @airbnb = airbnb
      @selected = selected
      @day_for = day_for
      @view = view
      @opened = opened
      @merge = merge
    end

    def to_h
      {
        month: agenda.month.iso8601,
        title: l(agenda.month, "%B %Y").capitalize,
        jump: jump,
        weeks: lazy(:weeks),
        past_weeks: past_weeks,
        airbnb: lazy(:airbnb_props),
        selected: selected.iso8601,
        opened: opened,
        day: lazy(:panel),
        strip: lazy(:strip),
        list: lazy(:list),
        note_types: writable? ? Note::TYPES.map { |value, label| { value: value, label: label } } : [],
        urls: { new_note: (view.notes_path if writable?) },
        merge: merge
      }
    end

    private

    attr_reader :agenda, :airbnb, :selected, :day_for, :view, :opened, :merge

    # Inertia évalue un bloc DANS le contrôleur (`instance_exec`) ; une méthode,
    # elle, garde le présentateur.
    def lazy(name) = method(name).to_proc

    # --- Le mois ---------------------------------------------------------------

    def jump
      (-3..3).map do |offset|
        target = agenda.month >> offset
        { label: l(target, "%b").capitalize, title: l(target, "%B %Y").capitalize,
          href: view.root_path(date: target.iso8601), current: offset.zero? }
      end
    end

    # Sur le mois en cours, les semaines déjà passées sont repliées (Michael
    # 2026-11-29), sauf quand l'adresse nomme un jour de ces semaines-là.
    def past_weeks
      this_week = Date.current.beginning_of_week
      return 0 if agenda.month != Date.current.beginning_of_month || selected < this_week

      agenda.weeks.count { |week| week.days.last < this_week }
    end

    def weeks = agenda.weeks.map { |week| week_props(week) }

    def week_props(week)
      {
        label: "Semaine du #{l(week.days.first, '%-d %B')}",
        lanes: week.lanes,
        days: week.days.map { |date| cell(date) },
        ribbons: week.ribbons.map { |ribbon| ribbon_props(ribbon) },
        free: week.free.map { |gite| { name: gite.name, lane: gite.lane, start: gite.start, span: gite.span } }
      }
    end

    def cell(date)
      out = date.month != agenda.month.month
      watchers = agenda.watchers_on(date)
      {
        date: date.iso8601,
        number: date.day,
        # Le 1er d'un autre mois dit son mois, pas son jour.
        short: l(date, out && date.day == 1 ? "%b" : "%a").capitalize.delete("."),
        label: l(date, "%A %-d %B").capitalize,
        today: date == Date.current,
        out: out,
        href: view.root_path(date: agenda.month.iso8601, jour: date.iso8601),
        watch: ("Veille : #{watchers.map(&:name).to_sentence}" if watchers.any?),
        watchers: watchers.first(2).map { |human| AvatarProps.for(human) },
        notes: agenda.notes_on(date).map { |note| note_props(note) }
      }
    end

    def ribbon_props(ribbon)
      stay = ribbon.stay
      platform = view.agenda_platform_label(ribbon)
      {
        key: "#{ribbon.key}-#{ribbon.start}",
        title: ribbon.title.to_s,
        detail: ribbon.detail,
        status: ribbon.status.to_s,
        family: ribbon.family.to_s,
        icon: ribbon.icon&.to_s,
        platform: (ribbon.platform if platform),
        start: ribbon.start, span: ribbon.span, lane: ribbon.lane, rows: ribbon.rows,
        # La maison : les étages pris, du plus haut au plus bas ; [] hors des gîtes.
        house: house(ribbon),
        # La petite salle, puis la grande ; [] si la bande n'en occupe aucune.
        halls: ribbon.halls,
        cont_left: ribbon.cont_left, cont_right: ribbon.cont_right,
        label: [ribbon.title, ribbon.detail, ("via #{platform}" if platform), Month::STATUS_LABELS[ribbon.status],
                view.agenda_stay_dates(stay)].compact.join(", "),
        href: view.agenda_ribbon_path(ribbon),
        # Ce que lit le mode fusion (`stays/StayMerge`).
        stay: stay && { id: stay.id, label: view.stay_short_label(stay), dates: view.stay_short_dates(stay) }
      }
    end

    def house(ribbon)
      return [] if ribbon.gites.empty?

      Array.new(agenda.gite_count) { |index| ribbon.gites.include?(index) }
    end

    def note_props(note)
      {
        id: note.id,
        body: note.body.to_s,
        color: note.color || "yellow",
        type: note.type_label,
        date: note.date.iso8601,
        day_label: l(note.date, "%A %-d %B"),
        url: (view.note_path(note) if writable?)
      }
    end

    # --- La ligne « Airbnb » -----------------------------------------------------

    AIRBNB_LABELS = { dates: "Dates différentes", missing: "À encoder" }.freeze

    def airbnb_props
      silent = airbnb.silent_lodgings
      {
        reservations: airbnb.entries.map { |entry| airbnb_entry(entry) },
        problem: ("Airbnb ne donne plus de nouvelles pour #{silent.map(&:name).to_sentence} : la ligne « Airbnb » n’est peut-être plus à jour." if silent.any?),
        settings_url: (view.lodgings_path if silent.any? && view.section_readable?(:full))
      }
    end

    # À d'autres dates, elle ouvre le séjour ; à encoder, la page de la
    # réservation sur Airbnb, où sont le nom et le montant.
    def airbnb_entry(entry)
      reservation = entry.reservation
      full = view.section_readable?(:full)
      stay = entry.booking&.stay
      dates = "du #{l(reservation.from_date, '%-d %B')} au #{l(reservation.to_date, '%-d %B')}"
      {
        id: reservation.id, start: reservation.from_date.iso8601, end: reservation.to_date.iso8601,
        title: reservation.lodging.name, status: entry.status.to_s, status_label: AIRBNB_LABELS.fetch(entry.status),
        code: reservation.code,
        label: ["Airbnb", reservation.lodging.name, dates, AIRBNB_LABELS.fetch(entry.status), reservation.code].compact.join(", "),
        stay_url: (view.stay_path(stay) if full && stay),
        url: (entry.booking ? view.booking_path(entry.booking) : reservation.url if full)
      }
    end

    # --- Le jour choisi ----------------------------------------------------------

    def panel
      day = day_for.call(selected)
      date = day.date
      {
        date: date.iso8601,
        title: l(date, "%A %-d %B").capitalize,
        tag: { 0 => "Aujourd’hui", 1 => "Demain" }[(date - Date.current).to_i],
        free: free_rooms(day),
        watch: watch(day),
        groups: PANEL_GROUPS.filter_map do |title, kinds|
          entries = day.entries.select { |entry| kinds.include?(entry.kind) }
          { title: title, entries: entries.map { |entry| panel_entry(entry) } } if entries.any?
        end,
        spaces: day.spaces.map { |row| { label: [row.space, row.title].compact.join(" · "), when: row.when } },
        meals: meals(day),
        notes: day.notes.map { |note| note_props(note) },
        sheet_url: view.day_details_path(date: date.iso8601),
        # Aussi sur un jour passé : on encode souvent un séjour après coup
        # (Michael, 2026-11-05).
        new_stay_url: (view.new_stay_path(date: date.iso8601) if writable?)
      }
    end

    def free_rooms(day)
      return "toutes les chambres" if day.all_rooms_free?

      day.free_rooms.map(&:name).to_sentence.presence || "aucune chambre"
    end

    def watch(day)
      watchers = day.watchers
      backups = day.backup_watchers
      {
        label: ["Veille : #{watchers.map(&:name).to_sentence.presence || 'personne'}",
                ("en renfort : #{backups.map(&:name).to_sentence}" if backups.any?)].compact.join(" · "),
        watchers: watchers.map { |human| AvatarProps.for(human) },
        backups: backups.first(3).map { |human| AvatarProps.for(human) },
        more: [backups.size - 3, 0].max
      }
    end

    def panel_entry(entry)
      { label: [entry.title, ShortHour.call(entry.time)].compact.join(" · "), stay_url: stay_url(entry),
        people: (entry.people if entry.people.to_i.positive?) }
    end

    def meals(day)
      return [] if day.meals_today.empty?

      lunch = day.lunch_covers
      dinner = day.dinner_covers
      waiting = day.dinner_covers_to_validate
      number = day.meals_today.size
      return [{ label: "#{number} #{number > 1 ? 'services' : 'service'} (goûter, buffet…)", covers: nil }] if lunch.zero? && dinner.zero?

      [({ label: "Midi", covers: lunch } if lunch.positive?),
       ({ label: waiting.positive? ? "Soir · dont #{waiting} à valider" : "Soir", covers: dinner } if dinner.positive?)].compact
    end

    # --- Le téléphone ------------------------------------------------------------

    # La semaine du jour choisi en pastilles, un point par chose qui s'y passe.
    def strip
      monday = selected.beginning_of_week
      {
        title: l(selected, "%B %Y").capitalize,
        previous: view.root_path(jour: (selected - 7).iso8601),
        next: view.root_path(jour: (selected + 7).iso8601),
        days: (monday..(monday + 6)).map do |date|
          { date: date.iso8601, letter: l(date, "%a")[0].upcase, number: date.day, label: l(date, "%A %-d %B").capitalize,
            today: date == Date.current, dots: [agenda.count_on(date), 3].min, href: view.root_path(jour: date.iso8601) }
        end
      }
    end

    def list = (0..6).map { |offset| list_day(day_for.call(selected + offset)) }

    def list_day(day)
      {
        date: day.date.iso8601,
        title: view.agenda_day_heading(day.date),
        watch: list_watch(day),
        entries: day.entries.map do |entry|
          kind, label = entry.status
          { time: ShortHour.call(entry.time), kind: ENTRY_LABELS[entry.kind], title: entry.title, detail: entry.detail.presence,
            status: kind && { kind: kind.to_s, label: label }, stay_url: stay_url(entry), event: entry.kind == :event }
        end
      }
    end

    # Qui veille, à droite de la date ; les renforts se lisent d'un clic.
    def list_watch(day)
      { watchers: day.watchers.map { |human| AvatarProps.for(human) },
        backups: day.backup_watchers.map { |human| AvatarProps.for(human) } }
    end

    # --- Mots et droits ------------------------------------------------------------

    def l(date, format) = I18n.l(date, format: format)
    def stay_url(entry) = (view.stay_path(entry.stay) if entry.stay && view.section_readable?(:full))
    def writable? = view.section_writable?(:full)
  end
end
