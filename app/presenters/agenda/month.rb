# frozen_string_literal: true

module Agenda
  # L'agenda EN RUBANS de la nouvelle interface (redesign, Michael 2026-10-24) :
  # le mois en semaines, chaque séjour en UNE bande qui court de l'après-midi
  # de son arrivée au matin de son départ. Deux séjours qui se suivent
  # partagent donc la même journée, comme dans la réalité du lieu.
  #
  # Rien n'est rechargé ici : on relit les hash `@grouped_*` que
  # `PagesController#load_occupation` a déjà remplis pour l'ancien calendrier,
  # jour par jour, à travers `Calendar::DayStayBlocks` (la même agrégation par
  # séjour que les cellules de l'ancienne grille). Cette classe ne fait que
  # recoudre les jours d'un même séjour en intervalles, les couper par semaine
  # et les ranger sur des lignes.
  #
  # L'unité est la DEMI-JOURNÉE : le jour d'indice i couvre les demis 2i
  # (matin) et 2i+1 (après-midi). Une nuit d dure de l'après-midi de d au matin
  # de d+1 ; une occupation de jour (salle, activité) couvre le jour entier.
  class Month
    # Une bande, telle que la grille la dessine dans UNE semaine.
    # `start` et `span` sont en demi-journées depuis le lundi (0..13).
    Ribbon = Struct.new(:key, :kind, :family, :status, :title, :detail, :icon, :start, :span,
                        :lane, :rows, :gites, :halls, :cont_left, :cont_right, :stay, :record, :platform, keyword_init: true)

    # Un gîte où personne ne dort : sa ligne le dit (`lane`, `start`, `span`).
    Free = Struct.new(:name, :lane, :start, :span, keyword_init: true)

    Week = Struct.new(:days, :ribbons, :lanes, :free, keyword_init: true)

    # Ce qu'on accumule pour un séjour (ou une occupation sans séjour) avant de
    # le découper en bandes. `beds` : où l'on dort ; `spaces` : ce qu'on occupe
    # de jour. Ils donnent la couleur de la bande (`family_of`). `gites` : les
    # lignes fixes qu'il occupe (`Agenda::Gites`), vide pour tout le reste.
    Item = Struct.new(:key, :kind, :status, :title, :resources, :halves, :stay, :record, :icon,
                      :beds, :spaces, :platform, :gites, :family, keyword_init: true)

    KINDS = %i[lodging room activity meal].freeze
    KIND_ORDER = { lodging: 0, room: 1, activity: 2, meal: 3 }.freeze

    TINY_HOUSE = /\Atiny( house)?\z/i
    KITCHEN = /\Acuisine\b/i
    # Les noms de la petite salle, puis de la grande (le dessin de la bande).
    HALLS = SpaceComposition::SPACE_NAMES_BY_KEY.values_at("petite_salle", "grande_salle").freeze

    STATUS = {
      "confirmed" => :ok,
      "pre_confirmed" => :pre
    }.freeze

    STATUS_LABELS = { ok: "Confirmé", pre: "Pré-confirmé", wait: "En attente" }.freeze

    attr_reader :month, :first_day, :last_day

    # `sources` : les hash `grouped_*` du contrôleur (mêmes clés que
    # `Calendar::DayStayBlocks`), plus `grouped_coworking_reservations`.
    def initialize(month:, sources:, events:, meals:)
      @month = month.to_date.beginning_of_month
      @first_day = @month.beginning_of_week
      @last_day = @month.end_of_month.end_of_week
      @sources = sources
      @coworking = sources[:grouped_coworking_reservations] || {}
      @events = Array(events)
      @meals = Array(meals)
    end

    def days = (@first_day..@last_day).to_a

    def weeks
      @weeks ||= days.each_slice(7).each_with_index.map do |week_days, index|
        ribbons = items.flat_map { |item| ribbons_for(item, index) }
        lanes = pack(ribbons)
        Week.new(days: week_days, ribbons: ribbons, lanes: lanes, free: free_gites(ribbons, week_days))
      end
    end

    def gite_count = gites.rows.size

    # Combien de choses se passent ce jour-là (les points de la bande des
    # jours, sur téléphone) : séjours, occupations, événements, repas seuls. Un
    # séjour qui a son gîte et sa salle sur deux bandes ne compte qu'une fois.
    def count_on(date)
      index = (date - @first_day).to_i
      items.select { |item| item.halves.include?(2 * index) || item.halves.include?((2 * index) + 1) }
           .uniq { |item| item.stay ? "stay-#{item.stay.id}" : item.key }.size
    end

    # Les notes du jour (sous les bandes de chaque jour, comme l'ancien
    # calendrier) et qui veille (à côté de la date). Une requête pour le mois.
    def notes_on(date)
      notes_by_date.fetch(date, [])
    end

    def watchers_on(date)
      watchers_by_date.fetch(date, [])
    end

    private

    def gites = @gites ||= Gites.new

    def notes_by_date
      @notes_by_date ||= Note.where(date: @first_day..@last_day).order(:created_at).group_by(&:date)
    end

    def watchers_by_date
      @watchers_by_date ||= HumanRole.selected.where(date: @first_day..@last_day, role_id: 1).includes(:human)
                                     .group_by(&:date).transform_values { |roles| roles.filter_map(&:human).uniq }
    end

    def items
      @items ||= begin
        by_key = {}
        # La veille du premier lundi aussi : une nuit qui la traverse fait
        # commencer la bande dès le matin du lundi, pas l'après-midi.
        ((@first_day - 1)..@last_day).each do |date|
          index = (date - @first_day).to_i
          blocks = Calendar::DayStayBlocks.new(date, **block_sources)
          blocks.stay_blocks.each do |block|
            rest = add_gites(by_key, block, index)
            add_stay_block(by_key, rest, index) if rest
          end
          blocks.no_stay_booking_groups.each { |group| add_orphan_booking(by_key, group, index) }
          blocks.no_stay_space_groups.each { |group| add_orphan_space(by_key, group, index) }
          blocks.no_stay_camping.each { |camping| add_orphan_global(by_key, camping, "Tentes", :tent, index) }
          blocks.no_stay_van.each { |van| add_orphan_global(by_key, van, "Van", :bed, index) }
          add_coworking(by_key, date, index)
        end
        @events.each { |event| add_event(by_key, event) }
        @meals.each { |meal| add_meal(by_key, meal) }
        by_key.values.each { |item| item.kind ||= :lodging }
        by_key.values.reject { |item| item.halves.empty? }
      end
    end

    def block_sources
      @sources.slice(:grouped_reservations, :grouped_space_reservations, :grouped_camping_bookings,
                     :grouped_van_bookings, :grouped_hamac_bookings, :grouped_activity_only_bookings,
                     :grouped_bare_stays)
    end

    # Le gîte d'un séjour a sa propre bande, sur ses lignes et sur ses seules
    # nuits ; la salle, les tentes ou la Tiny house du même groupe restent à
    # part (Michael, 2027-01-01). Rend ce qui reste à dessiner du bloc, ou nil.
    def add_gites(by_key, block, index)
      inside, outside = block.booking_groups.partition { |group| in_gites?(group) }
      return block if inside.empty?

      stay = block.stay
      add_gite_night(by_key, "stay-#{stay.id}", inside, index, stay: stay, record: stay, status: status_for(stay.status))
      rest = block.dup.tap { |copy| copy.booking_groups = outside }
      rest if rest.overnight? || rest.space_groups.any? || rest.terrace_bookings.any? || rest.activity_bookings.any?
    end

    def in_gites?(group)
      group.reservations.any? { |reservation| gites.room_ids.include?(reservation.room_id) }
    end

    # Une bande par façon d'occuper la maison : un groupe qui passe de la
    # Hulotte au Grand-Duc en cours de séjour en a deux.
    def add_gite_night(by_key, key, groups, index, **attributes)
      stretch = gites.stretch(groups.flat_map(&:reservations).select { |reservation| gites.room_ids.include?(reservation.room_id) })
      item = (by_key["#{key}-gite-#{stretch.label}"] ||= Item.new(key: "#{key}-gite-#{stretch.label.parameterize}", kind: :lodging,
                                                                resources: [stretch.label], gites: stretch.rows,
                                                                family: stretch.family, halves: Set.new, **attributes))
      add_halves(item, (2 * index) + 1, (2 * index) + 3)
      item.platform ||= groups.filter_map { |group| ota_platform(group.booking) }.first
    end

    def add_stay_block(by_key, block, index)
      stay = block.stay
      item = (by_key["stay-#{stay.id}"] ||= Item.new(key: "stay-#{stay.id}", stay: stay, record: stay,
                                                     status: status_for(stay.status), resources: [],
                                                     halves: Set.new))
      bare_night = block.bare && stay.departure_date.to_date > stay.arrival_date.to_date
      if block.overnight? || bare_night
        add_halves(item, (2 * index) + 1, (2 * index) + 3)
      else
        add_halves(item, 2 * index, (2 * index) + 2)
      end
      item.kind = merge_kind(item.kind, kind_for(block))
      item.icon ||= :bed if block.booking_groups.any?
      item.icon ||= :tent if block.camping_bookings.any? || block.hamac_bookings.any?
      item.resources |= resources_for(block)
      item.beds = Array(item.beds) | beds_for(block)
      item.spaces = Array(item.spaces) | spaces_for(block)
      item.platform ||= block.booking_groups.filter_map { |group| ota_platform(group.booking) }.first
    end

    def kind_for(block)
      return :lodging if block.overnight?
      return :room if block.space_groups.any? || block.terrace_bookings.any?
      return :activity if block.activity_bookings.any?
      return :meal if block.bare && block.stay.meal_orders.any?

      :lodging
    end

    # Un séjour qui dort sur place ET loue une salle reste un hébergement :
    # la sorte la plus « lourde » l'emporte.
    def merge_kind(current, other)
      return other if current.nil?

      KIND_ORDER.fetch(other) < KIND_ORDER.fetch(current) ? other : current
    end

    # La couleur de la bande (Michael 2026-12-22) : Tiny house, hébergements,
    # cuisine et salles ont chacun la leur. Un séjour qui mêle la Tiny house et
    # des tentes est un hébergement ; la cuisine louée avec une salle, une salle.
    # Chaque gîte a la sienne (Michael, 2027-01-01), donnée par `Agenda::Gites`.
    def family_of(item)
      return item.family if item.family

      case item.kind
      when :lodging then only?(item.beds, TINY_HOUSE) ? :tiny : :lodging
      when :room then only?(item.spaces, KITCHEN) ? :kitchen : :room
      else item.kind
      end
    end

    # Quelle salle la bande occupe, la petite puis la grande (Michael,
    # 2027-01-01) ; [] pour tout le reste, cuisine seule comprise.
    def halls_of(item)
      return [] unless family_of(item) == :room

      taken = HALLS.map { |names| (names & Array(item.spaces)).any? }
      taken.any? ? taken : []
    end

    def only?(names, pattern)
      names.present? && names.all? { |name| name.match?(pattern) }
    end

    def resources_for(block)
      names = beds_for(block) + spaces_for(block)
      names += block.activity_bookings.map { |booking| booking.experience_availability&.experience&.name }
      names.compact_blank.uniq
    end

    def beds_for(block)
      names = block.booking_groups.map { |group| bed_name(group.booking, group) }
      names << "Tentes" if block.camping_bookings.any?
      names << "Van" if block.van_bookings.any?
      names << "Hamacs" if block.hamac_bookings.any?
      names.compact_blank.uniq
    end

    def spaces_for(block)
      names = block.space_groups.flat_map { |group| group.space_reservations.map { |sr| space_name(sr.space) } }
      names << "Terrasse" if block.terrace_bookings.any?
      names.compact_blank.uniq
    end

    # « Cuisine professionnelle » tient sur une ligne en « Cuisine » (Michael
    # 2026-12-22) ; le nom complet reste partout ailleurs.
    def space_name(space)
      space&.name&.match?(KITCHEN) ? "Cuisine" : space&.name
    end

    # Le gîte entier, sinon les chambres louées.
    def bed_name(booking, group)
      booking.lodging&.name.presence ||
        group.reservations.map { |reservation| reservation.room&.name }.compact.uniq.join(", ")
    end

    # Airbnb ou Booking.com, sinon nil : le badge de la bande.
    def ota_platform(booking)
      booking.platform if Stay::OTA_PLATFORMS.include?(booking.platform)
    end

    def add_orphan_booking(by_key, group, index)
      booking = group.booking.object
      key = "booking-#{booking.id}"
      if in_gites?(group)
        return add_gite_night(by_key, key, [group], index, record: booking, status: status_for(booking.status),
                                                           title: booking.group_name.presence || booking.name)
      end

      item = (by_key[key] ||= Item.new(key: key, kind: :lodging, record: booking, icon: :bed,
                                       status: status_for(booking.status), resources: [], halves: Set.new,
                                       title: booking.group_name.presence || booking.name))
      add_halves(item, (2 * index) + 1, (2 * index) + 3)
      item.resources |= [bed_name(booking, group)]
      item.beds = item.resources
      item.platform = ota_platform(booking)
    end

    def add_orphan_space(by_key, group, index)
      space_booking = group.space_booking.object
      key = "space-#{space_booking.id}"
      item = (by_key[key] ||= Item.new(key: key, kind: :room, record: space_booking,
                                       status: status_for(space_booking.status), resources: [], halves: Set.new,
                                       title: space_booking.group_name.presence || space_booking.name))
      add_halves(item, 2 * index, (2 * index) + 2)
      item.resources |= group.space_reservations.map { |sr| space_name(sr.space) }.compact
      item.spaces = item.resources
    end

    def add_orphan_global(by_key, record, label, icon, index)
      key = "#{record.class.name.underscore}-#{record.id}"
      item = (by_key[key] ||= Item.new(key: key, kind: :lodging, record: nil, icon: icon,
                                       status: status_for(record.try(:status)), resources: [label], halves: Set.new,
                                       title: record.try(:name).presence || label))
      add_halves(item, (2 * index) + 1, (2 * index) + 3)
    end

    # Le coworking reste un bloc par jour (« Coworking 2/3 ») : il ne vit pas
    # dans les séjours, et deux jours de suite ne sont pas les mêmes personnes.
    def add_coworking(by_key, date, index)
      return if index.negative?

      reservations = Array(@coworking[date])
      return if reservations.empty?

      key = "coworking-#{date}"
      item = Item.new(key: key, kind: :room, status: :ok, title: "Coworking #{reservations.size}/3",
                      resources: reservations.map { |reservation| reservation.customer&.name }.compact.uniq,
                      halves: Set.new, record: nil)
      add_halves(item, 2 * index, (2 * index) + 2)
      by_key[key] = item
    end

    # Un événement du lieu : ses jours entiers, l'heure dans le détail. Une
    # demi-journée suffirait au calcul, mais une soirée réduite à un demi-jour
    # n'est plus lisible.
    def add_event(by_key, event)
      record = event.respond_to?(:object) ? event.object : event
      return if record.starts_at.nil?

      from = record.starts_at
      to = [record.ends_at.presence || from, from].max
      key = "event-#{record.id}"
      item = Item.new(key: key, kind: :activity, status: :event, title: record.name, record: record,
                      resources: [[ShortHour.call(from.strftime("%H:%M")), record.location.presence].compact.join(" · ")], halves: Set.new)
      add_halves(item, 2 * (from.to_date - @first_day).to_i, (2 * (to.to_date - @first_day).to_i) + 2)
      by_key[key] = item
    end

    # Un repas SANS séjour (traiteur, buffet pour un voisin) : son jour. Les
    # repas d'un séjour vivent dans sa bande.
    def add_meal(by_key, meal)
      return if meal.date.nil?

      index = (meal.date - @first_day).to_i
      key = "meal-#{meal.id}"
      item = Item.new(key: key, kind: :meal, status: :meal, title: meal.client_label, record: meal,
                      resources: [[meal.moment_label&.downcase, meal.people].compact.join(", ")], halves: Set.new)
      add_halves(item, 2 * index, (2 * index) + 2)
      by_key[key] = item
    end

    def add_halves(item, from, to)
      (from...to).each { |half| item.halves << half }
    end

    def status_for(status)
      STATUS.fetch(status.to_s, :wait)
    end

    # Les bandes d'un élément dans la semaine `week` : une par suite continue
    # de demi-journées, coupée aux bords de la semaine.
    def ribbons_for(item, week)
      low = 14 * week
      high = low + 14
      title = item.title || label_for(item.stay)
      runs(item.halves.to_a.sort).filter_map do |from, to|
        start = [from, low].max
        finish = [to, high].min
        next if finish <= start

        Ribbon.new(key: item.key, kind: item.kind, family: family_of(item), status: item.status, icon: item.icon,
                   title: title, detail: (item.resources - [title]).join(" + ").presence,
                   start: start - low, span: finish - start, cont_left: from < low, cont_right: to > high,
                   stay: item.stay, record: item.record, platform: item.platform, gites: item.gites || [],
                   halls: halls_of(item), rows: 1)
      end
    end

    def label_for(stay)
      return nil if stay.nil?

      stay.decorate.display_name.presence || "Séjour ##{stay.id}"
    end

    def runs(halves)
      halves.slice_when { |a, b| b != a + 1 }.map { |run| [run.first, run.last + 1] }
    end

    # Rangement sur des lignes : d'abord celles des gîtes, toujours là et
    # toujours dans le même ordre ; puis les autres hébergements, puis le reste ;
    # dans chaque groupe par jour de début, la plus longue d'abord, chaque bande
    # sur la première ligne libre. Un départ du matin et une arrivée de
    # l'après-midi tiennent sur la même ligne.
    def pack(ribbons)
      lanes = Array.new(gites.rows.size) { [] }
      housed, others = ribbons.partition { |ribbon| ribbon.gites.any? }
      others += housed.sort_by { |r| [STATUS_RANK.fetch(r.status, 3), r.start, -r.span, r.title.to_s] }
                      .reject { |ribbon| settle(ribbon, lanes) }
      others.sort_by { |r| [r.kind == :lodging ? 0 : 1, r.start, -r.span, r.title.to_s] }.each do |ribbon|
        fixed = gites.rows.size
        lane = (fixed...lanes.size).find { |index| room_on?(lanes[index], ribbon) } || lanes.size
        (lanes[lane] ||= []) << extent(ribbon)
        ribbon.lane = lane
      end
      [lanes.size, 1].max
    end

    # Deux demandes pour le même gîte la même nuit : la plus avancée garde la
    # ligne, l'autre passe dessous, avec sa maison et son nom de gîte.
    STATUS_RANK = { ok: 0, pre: 1, wait: 2 }.freeze

    def settle(ribbon, lanes)
      return false unless ribbon.gites.all? { |index| room_on?(lanes[index], ribbon) }

      ribbon.gites.each { |index| lanes[index] << extent(ribbon) }
      ribbon.lane = ribbon.gites.min
      ribbon.rows = ribbon.gites.size
      true
    end

    def extent(ribbon) = [ribbon.start, ribbon.start + ribbon.span]

    def room_on?(taken, ribbon)
      start, finish = extent(ribbon)
      taken.none? { |from, to| from < finish && start < to }
    end

    # Là où personne ne dort, même en attente : une demande passée sous la ligne
    # laisse sa nuit vide, sans la dire libre.
    def free_gites(ribbons, week_days)
      gites.rows.each_index.flat_map do |index|
        taken = ribbons.select { |ribbon| ribbon.gites.include?(index) }
                       .flat_map { |ribbon| (ribbon.start...(ribbon.start + ribbon.span)).to_a }
        taken += gites.closed_nights(index, (week_days.first - 1)..week_days.last)
                      .flat_map { |date| [(2 * (date - week_days.first).to_i) + 1, (2 * (date - week_days.first).to_i) + 2] }
        runs((0...14).to_a - taken).map do |from, to|
          Free.new(name: gites.name_of(index), lane: index, start: from, span: to - from)
        end
      end
    end
  end
end
