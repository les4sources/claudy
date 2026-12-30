module Stays
  # Mise à jour de la composition d'un séjour existant depuis le CRUD admin
  # (epic #66, Phase 1). Symétrique de `Reservations::Builder` (création) mais
  # côté édition : on RÉCONCILIE l'occupation d'hébergement et les activités du
  # séjour à partir d'un `Reservations::Draft` reconstruit depuis le formulaire —
  # toujours SANS Stripe et sans email de confirmation forcé.
  #
  # Choix de conception :
  #   - Le CLIENT est upserté par email (même mécanisme que le Builder) : que
  #     l'admin sélectionne un client existant ou en crée un à la volée, le
  #     formulaire remplit les coordonnées du draft, et on retrouve/complète le
  #     `Customer` par son email normalisé.
  #   - L'HÉBERGEMENT : on met à jour le `Booking` d'occupation existant, ou on en
  #     crée un s'il n'y en a pas. On NE TOUCHE PAS au `status`/`email` du Booking
  #     à l'édition (ces deux changements déclenchent l'email client via
  #     `Booking#notify_customer_on_update`) — l'admin ne doit jamais spammer le
  #     client en éditant la compo. Le statut fait foi au niveau du Stay ; il est
  #     recopié sur les réservables en fin de run, email coupé
  #     (`propagate_status_to_bookables!`), car le veto de dispo lit le leur.
  #   - Les ACTIVITÉS : réconciliation ensembliste, bornée au périmètre de
  #     l'utilisateur (`ExperienceAvailability.for_user`) — un porteur n'annule et
  #     ne crée que sur SES créneaux, jamais sur ceux d'un autre.
  #   - Le TOTAL et les DATES sont recalculés par `Stay#recompute_aggregates!`
  #     (source unique déjà éprouvée : bookables + activités actives).
  class AdminUpdater < ServiceBase
    include SpaceComposition
    include CampingComposition
    # Hamacs (issue #138) : persistés et réconciliés comme le camping/van.
    include HamacComposition
    include LinenComposition
    include MealComposition
    include TerraceComposition
    include ExtraLodgingComposition

    class Invalid < StandardError; end

    # `confirmed_activities` : celles que cette modification vient de confirmer.
    attr_reader :stay, :availability_warning, :space_warning, :confirmed_activities

    # `price_override_cents` / `platform` / `source` (epic #81, Phase 3) : prix
    # imposé, attribution OTA du Booking et canal du Stay. `price_override_cents`
    # est appliqué TEL QUEL — nil le RETIRE (retour au devis B2C). Ce service est
    # le canal admin exclusif : aucun garde-fou public à prévoir ici.
    def initialize(stay:, draft:, status: nil, skip_availability: false, user: nil,
                   price_override_cents: nil, platform: nil, source: nil)
      @stay = stay
      @draft = draft
      @requested_status = status
      @skip_availability = skip_availability
      @user = user
      @requested_price_override_cents = price_override_cents
      @requested_platform = platform
      @requested_source = source
      @confirmed_activities = []
      @report_errors = true
    end

    def run
      run!
      true
    rescue Invalid, ServiceError => e
      set_error_message(e.message)
      false
    rescue => e
      Sentry.capture_exception(e)
      set_error_message("Une erreur est survenue lors de la mise à jour du séjour.")
      false
    end

    def run!
      validate!
      ActiveRecord::Base.transaction do
        # `price_override_cents` est posé AVANT le recompute final : ce dernier
        # honore l'override (total = override) tout en gardant les dates dérivées
        # de la composition. nil retire l'override → le recompute reprend le devis.
        @stay.update!(
          customer:             upsert_customer!,
          status:               stay_status,
          source:               stay_source,
          arrival_time:         @draft.arrival_time,
          departure_time:       @draft.departure_time,
          # Catégorie (Michael 2026-07-21) : reflète le `<select>` du form admin,
          # reconstruit par `DraftReconstructor` à l'ouverture — donc une édition
          # sans y toucher la PRÉSERVE. Vidée → nil.
          category:             @draft.category,
          dogs_count:           @draft.dogs_count.to_i,
          # Personnes du séjour, avec ou sans nuitée (Michael, 2026-12-22).
          adults:               @draft.adults.to_i.positive? ? @draft.adults : nil,
          children:             @draft.children.to_i.positive? ? @draft.children : nil,
          linen_included:       @draft.linen_included,
          price_override_cents: @requested_price_override_cents.presence
        )
        # Séjour vide : rien dont dériver les dates, `recompute_aggregates!` les
        # préserve — on pose donc celles du formulaire.
        @stay.update!(arrival_date: @draft.arrival_date, departure_date: @draft.departure_date) if empty_composition?
        reconcile_lodging!
        reconcile_spaces!
        reconcile_camping!
        reconcile_van!
        reconcile_hamacs!
        reconcile_linens!
        reconcile_meals!(@stay, @draft)
        # Terrasse (ADMIN uniquement, décision Michael 2026-07-20) : rebuild complet
        # des occupations `CampingBooking` de kind "terrasse", indépendamment du
        # camping (tente). Ce canal EST admin — aucun garde-fou public à prévoir.
        reconcile_terrace!(@stay, @draft)
        reconcile_experiences!
        propagate_status_to_bookables!
        @stay.recompute_aggregates!
      end
      # Espaces DEVISÉS mais non persistables (aucune `Space` correspondante) :
      # remontés à l'admin plutôt que perdus en silence (issue #75).
      @space_warning = unresolved_space_warning(@draft)
      true
    end

    private

    def empty_composition?
      !(@draft.lodging.present? || draft_has_spaces?(@draft) ||
        draft_has_camping?(@draft) || draft_has_van?(@draft) ||
        @draft.bookable_experiences? || draft_has_meals?(@draft) ||
        draft_has_terrace?(@draft) || draft_has_hamacs?(@draft))
    end

    def empty_stay_dates?
      @draft.arrival_date.present? && @draft.departure_date.present? &&
        @draft.departure_date >= @draft.arrival_date
    end

    def validate!
      # Nuits requises UNIQUEMENT pour les réservables à la nuit (hébergement,
      # camping, van). Les compositions sans nuitée — espace en journée sèche
      # (0 nuit), activités seules, repas seuls — sont légitimes (issue #80).
      raise_invalid("Veuillez choisir des dates valides.") if requires_nights? && @draft.nights < 1
      # Activités seules et repas seuls sont des compositions légitimes (issue
      # #80). Le séjour VIDE aussi (Michael, 2026-10-19), à condition d'être
      # daté : ce sont alors les dates du formulaire qui le situent (cf. `run!`).
      if empty_composition? && !empty_stay_dates?
        raise_invalid("Veuillez choisir les dates du séjour.")
      end
      # Email facultatif en admin (issue #232) — mais une adresse SAISIE et mal
      # formée reste refusée : une coquille ne doit pas devenir un client muet.
      if @draft.email.present? && !Customer.exploitable_email?(@draft.email)
        raise_invalid("Veuillez préciser une adresse email valide pour le client.")
      end
      raise_invalid(Reservations::Draft::ORGANIZATION_NAME_MISSING) if @draft.organization_name_missing?
      # Chambres seules (epic #81, Phase 5) : au moins une chambre cochée.
      if @draft.lodging.present? && @draft.rooms_mode? && @draft.room_ids.blank?
        raise_invalid("Veuillez sélectionner au moins une chambre pour une réservation de chambres seules.")
      end
      # Revue Forge F1 : chambres toutes étrangères au gîte = params forgés,
      # jamais une saisie UI — refus explicite plutôt qu'occupation fantôme.
      if @draft.lodging.present? && @draft.rooms_mode? && @draft.room_ids.present? &&
         @draft.lodging.rooms.where(id: @draft.room_ids).none?
        raise_invalid("Les chambres sélectionnées n'appartiennent pas à cet hébergement.")
      end
      check_availability!
      check_space_availability!
      check_outdoor_capacity!
      check_hamac_stock!
    end

    # Stock hamacs (issue #138), en EXCLUANT les propres réservations du séjour
    # édité — sinon un séjour déjà confirmé avec hamacs se bloquerait lui-même.
    def check_hamac_stock!
      message = hamac_stock_message(@draft, excluding_id: existing_hamac_bookings(@stay).map(&:id).presence)
      return if message.nil?

      if @skip_availability
        @availability_warning =
          [@availability_warning,
           "#{message} — séjour enregistré en forçant la disponibilité."].compact.join(" ")
      else
        raise_invalid(message)
      end
    end

    # Réservables facturés À LA NUIT : ils exigent au moins une nuit. Espaces
    # (forfait date+période), activités et repas n'en exigent pas (issue #80).
    def requires_nights?
      @draft.lodging.present? || draft_has_camping?(@draft) || draft_has_van?(@draft) ||
        draft_has_hamacs?(@draft)
    end

    # Camping / van : capacité globale (epic #66, Phase 3), en ignorant les
    # réservables PROPRES au séjour (sinon l'édition d'un séjour camping-seul se
    # bloquerait elle-même). Même logique de force que l'hébergement/espaces.
    def check_outdoor_capacity!
      # On exclut TOUTES les propres réservations plein air du séjour (une plage
      # par nuit possible désormais), sinon l'édition d'un séjour camping/van se
      # bloquerait elle-même. Grille → capacité nuit par nuit ; sinon pleine fenêtre.
      camping_ids = existing_camping_bookings(@stay).map(&:id)
      van_ids     = existing_van_bookings(@stay).map(&:id)
      messages =
        if draft_per_night_grid?(@draft)
          [camping_grid_capacity_message(@draft, excluding_id: camping_ids.presence),
           van_grid_capacity_message(@draft,     excluding_id: van_ids.presence)].compact
        else
          [camping_capacity_message(@draft, excluding_id: camping_ids.presence),
           van_capacity_message(@draft,     excluding_id: van_ids.presence)].compact
        end
      return if messages.empty?

      if @skip_availability
        forced = messages.map { |m| "#{m} — séjour enregistré en forçant la disponibilité." }
        @availability_warning = [@availability_warning, *forced].compact.join(" ")
      else
        raise_invalid(messages.join(" "))
      end
    end

    def check_availability!
      return if @draft.lodging.blank?

      pris = unavailable_lodgings
      return if pris.empty?

      if @skip_availability
        @availability_warning =
          "Ces dates ne sont plus disponibles pour #{pris.map(&:name).to_sentence} — " \
          "séjour enregistré en forçant la disponibilité (surbooking / saisie a posteriori)."
      else
        raise_invalid("Ces dates ne sont plus disponibles pour cet hébergement (#{pris.map(&:name).to_sentence}).")
      end
    end

    # Dispo de l'hébergement à l'édition. Mode gîte entier : `available_between?`
    # (comportement historique inchangé). Mode chambres seules (epic #81, Phase 5) :
    # dispo des chambres cochées, en EXCLUANT la propre occupation du séjour édité
    # (sinon un séjour confirmé se bloquerait lui-même à chaque réenregistrement).
    # Dispo en édition, mode gîte entier comme chambres seules : on vérifie les
    # Reservation confirmées sur les chambres visées en EXCLUANT TOUS les
    # Booking du séjour édité (revue Forge F4 : `.first` seul laissait un
    # éventuel second Booking auto-bloquer le séjour ; et le mode gîte entier
    # ne s'excluait pas du tout — un séjour confirmé se bloquait lui-même).
    # Déléguée à `Stays::LodgingAvailability` (issue #133) : la demande de
    # modification client doit appliquer EXACTEMENT la même règle de dispo que
    # la validation admin. Le corps a été déplacé tel quel, sans changement.
    def unavailable_lodgings
      Stays::LodgingAvailability.new(stay: @stay, draft: @draft).unavailable_lodgings
    end

    # Dispo espaces capacity-aware (`Space#available_on?`), même logique de force
    # que l'hébergement. On ignore les créneaux DÉJÀ portés par le SpaceBooking du
    # séjour (sinon l'édition d'un séjour espaces-seuls se bloquerait elle-même).
    def check_space_availability!
      specs     = space_reservation_specs(@draft)
      own       = own_space_reservation_keys
      conflicts = space_availability_conflicts(specs, category: @draft.category)
                    .reject { |c| own.include?([c[:space].id, c[:date]]) }
      return if conflicts.empty?

      names = conflicts.map { |c| c[:space].name }.uniq.join(", ")
      if @skip_availability
        message = "Espace(s) déjà complet(s) à ces dates : #{names} — " \
                  "séjour enregistré en forçant la disponibilité."
        @availability_warning = [@availability_warning, message].compact.join(" ")
      else
        raise_invalid("Espace(s) déjà complet(s) à ces dates : #{names}.")
      end
    end

    # (space_id, date) déjà réservés par le SpaceBooking courant du séjour.
    def own_space_reservation_keys
      sb = existing_space_booking(@stay)
      return [].to_set if sb.nil?
      sb.space_reservations.map { |r| [r.space_id, r.date] }.to_set
    end

    # Même règle d'identité que `Reservations::Builder#upsert_customer!` (issue
    # #232) : `customer_id` d'abord, email ensuite, jamais de recherche par email
    # vide — qui rattacherait tous les séjours sans email au même client.
    def upsert_customer!
      if (existing = find_customer_by_id)
        existing.first_name = @draft.first_name if existing.first_name.blank?
        existing.last_name  = @draft.last_name  if existing.last_name.blank?
        existing.phone      = @draft.phone      if existing.phone.blank?
        existing.save! if existing.changed?
        return existing
      end

      email = Customer.normalize_email(@draft.email)
      customer = email.present? ? Customer.where(email: email).first_or_initialize : Customer.new
      customer.email = email
      customer.first_name = @draft.first_name if customer.first_name.blank?
      customer.last_name  = @draft.last_name  if customer.last_name.blank?
      customer.phone      = @draft.phone      if customer.phone.blank?
      # Type + nom d'organisation (addendum) : seulement à la création d'un
      # nouveau client — jamais de bascule silencieuse d'un client existant.
      if customer.new_record?
        customer.customer_type = @draft.customer_type if @draft.customer_type.present?
        customer.organization_name = @draft.organization_name if @draft.organization_name.present?
      end
      customer.save!
      customer
    end

    def find_customer_by_id
      return nil if @draft.customer_id.blank?

      Customer.find_by(id: @draft.customer_id)
    end

    def reconcile_lodging!
      bookings = LodgingBookings.for(@stay)
      booking  = bookings.main
      extra    = bookings.extra

      # Séjour « espaces seuls » (epic #66, Phase 2) : plus d'hébergement au
      # draft → on détache et libère l'occupation existante (soft-delete du
      # StayItem ET du Booking, pour rendre les dates au calendrier).
      if @draft.lodging.blank?
        detach_lodging_bookings!
        return
      end

      # Prix de l'hébergement PUR (epic #66, Phase 3) : hors espaces, hors
      # camping/van/repas (chacun sur son propre modèle) et hors activités.
      # Additionner tous les réservables + repas redonne exactement le total prévu.
      price = @draft.quote.lodging_only_cents

      if booking
        # NB : ni `status` ni `email` ici — voir l'en-tête de classe (anti-email).
        # `platform` (attribution OTA, epic #81) est en revanche propagé : son
        # changement ne déclenche AUCUN email (cf. `notify_customer_on_update`).
        booking.update!(
          lodging_id:        @draft.lodging.id,
          from_date:         @draft.arrival_date,
          to_date:           @draft.departure_date,
          adults:            [@draft.adults, 1].max,
          children:          @draft.children.to_i,
          group_name:        @draft.group_name,
          firstname:         @draft.first_name,
          lastname:          @draft.last_name,
          phone:             @draft.phone,
          platform:          booking_platform(booking.platform),
          price_cents:       price,
          shown_price_cents: price
        )
      else
        booking = Booking.new(
          firstname:         @draft.first_name,
          lastname:          @draft.last_name,
          email:             Customer.normalize_email(@draft.email),
          phone:             @draft.phone,
          group_name:        @draft.group_name,
          from_date:         @draft.arrival_date,
          to_date:           @draft.departure_date,
          adults:            [@draft.adults, 1].max,
          children:          @draft.children.to_i,
          status:            stay_status,
          payment_status:    "pending",
          platform:          booking_platform,
          lodging_id:        @draft.lodging.id,
          price_cents:       price,
          shown_price_cents: price
        )
        booking.generate_token
        booking.save!
        @stay.stay_items.create!(bookable: booking)
      end

      # Reconstruction PROPRE des Reservation de chambres (epic #81, Phase 5). Le
      # changement d'hébergement, de dates OU de chambres cochées doit se refléter
      # dans les Reservation qui portent l'occupation (calendrier + veto de dispo).
      # On les rebâtit intégralement pour rester la source de vérité : gîte entier
      # → toutes les chambres du gîte ; chambres seules → le sous-ensemble coché.
      rebuild_reservations!(booking)
      kept = [booking, reconcile_extra_lodging!(extra)].compact
      detach_lodging_bookings!(except: kept)
    end

    # La tiny house louée en plus du gîte (Michael, 2026-12-22) : créée,
    # mise à jour, ou nil quand le formulaire ne la porte plus.
    def reconcile_extra_lodging!(existing)
      return nil if @draft.extra_lodging.nil?

      price = @draft.quote.extra_lodging_cents
      return update_extra_lodging!(existing, draft: @draft, price_cents: price) if existing

      persist_extra_lodging!(stay: @stay, draft: @draft, status: stay_status,
                             platform: booking_platform, price_cents: price)
    end

    # Le formulaire ne porte qu'une occupation d'hébergement (modèle mono-Booking,
    # issue #138), plus l'éventuelle tiny house d'appoint. Un autre Booking,
    # laissé par une fusion ou l'historique, n'était jamais touché à l'édition : ses dates gardaient le séjour ouvert (séjour
    # #1438, date de fin restée en avril après un passage en janvier). Le
    # formulaire faisant foi, on le détache et on libère ses nuits.
    def detach_lodging_bookings!(except: [])
      @stay.stay_items.where(bookable_type: "Booking").where.not(bookable_id: except.map(&:id)).each do |item|
        extra = item.bookable
        item.soft_delete!(validate: false)
        next unless extra

        extra.reservations.destroy_all
        extra.soft_delete!(validate: false)
      end
    end

    # Rebâtit les Reservation {room, date} de l'occupation depuis le draft courant.
    # Idempotent : détruit d'abord l'existant, puis reconstruit sur [arrivée, départ).
    def rebuild_reservations!(booking)
      booking.reservations.destroy_all
      rooms = reservation_rooms
      return if rooms.blank?
      rooms.each do |room|
        (booking.from_date..(booking.to_date - 1.day)).each do |date|
          booking.reservations.create!(room: room, date: date)
        end
      end
    end

    # Chambres de l'occupation : sous-ensemble coché (mode rooms, borné au gîte) ou
    # toutes les chambres du gîte (mode lodging). Miroir de `Reservations::Builder`.
    def reservation_rooms
      return Room.none if @draft.lodging.blank?
      if @draft.rooms_mode?
        @draft.lodging.rooms.where(id: @draft.room_ids)
      else
        @draft.lodging.rooms
      end
    end

    # Le statut fait foi au niveau du Stay, mais le VETO de disponibilité (et le
    # calendrier public) lit celui des réservables : `Lodging#available_between?`
    # ne compte que les `Reservation` d'un Booking `confirmed`/`pre_confirmed`.
    # Sans propagation, un séjour passé en « confirmé » par ce formulaire gardait
    # un Booking `pending` → gîte affiché LIBRE et réservable une seconde fois
    # (Grand-Duc, réveillon 2026, séjour 1506). Même mécanique que
    # `Stays::QuickStatusUpdater` : `skip_customer_notification` coupe l'email
    # client du réservable — la confirmation client vit au niveau du séjour.
    def propagate_status_to_bookables!
      return if @stay.status.blank?

      @stay.bookables.each do |bookable|
        next unless bookable.respond_to?(:status)
        next if bookable.status == @stay.status

        bookable.skip_customer_notification = true if bookable.respond_to?(:skip_customer_notification=)
        bookable.update!(status: @stay.status)
      end
    end

    # Réconcilie l'occupation d'ESPACES du séjour (epic #66, Phase 2) : rebuild
    # complet des `SpaceReservation` depuis le draft. Comme pour l'hébergement,
    # on NE TOUCHE PAS au `status`/`email` du SpaceBooking à l'édition (l'update
    # de statut déclenche l'email client — anti-spam admin).
    def reconcile_spaces!
      specs         = space_reservation_specs(@draft)
      space_booking = existing_space_booking(@stay)

      # Plus d'espace au draft → on détache/soft-delete un éventuel SpaceBooking.
      if specs.empty?
        if space_booking
          @stay.stay_items.where(bookable_type: "SpaceBooking").each { |i| i.soft_delete!(validate: false) }
          space_booking.soft_delete!(validate: false)
        end
        return
      end

      price = @draft.quote.spaces_cents
      dates = specs.map { |s| s[:date] }

      if space_booking
        space_booking.space_reservations.destroy_all
        space_booking.assign_attributes(
          firstname:   @draft.first_name,
          lastname:    @draft.last_name,
          phone:       @draft.phone,
          group_name:  @draft.group_name,
          persons:     space_booking_persons(@draft) || space_booking.persons,
          from_date:   @draft.arrival_date || dates.min,
          to_date:     @draft.departure_date || dates.max,
          price_cents: price
        )
        space_booking.save!
        specs.each do |spec|
          space_booking.space_reservations.create!(space: spec[:space], date: spec[:date], duration: spec[:duration])
        end
      else
        persist_space_booking!(
          stay:        @stay,
          draft:       @draft,
          specs:       specs,
          status:      @stay.status,
          price_cents: price
        )
      end
    end

    # Réconcilie le CAMPING du séjour (epic #66, Phase 3) : crée / met à jour /
    # détache le CampingBooking selon le draft. Comme pour l'hébergement, on ne
    # touche ni au token ni à l'email à l'édition.
    def reconcile_camping!
      unless draft_has_camping?(@draft)
        detach_camping_bookings!(@stay)
        return
      end

      price = @draft.quote.camping_cents

      # Grille par nuit → reconstruction INTÉGRALE des plages (comme les chambres
      # dans `rebuild_reservations!`) : détacher l'existant puis recréer une plage
      # par tranche contiguë. Une nuit modifiée recompose proprement les plages.
      if draft_per_night_grid?(@draft)
        detach_camping_bookings!(@stay)
        persist_camping_ranges!(stay: @stay, draft: @draft, status: @stay.status, total_price_cents: price)
        return
      end

      # Repli pleine-fenêtre (admin historique / emails legacy) : update en place.
      camping = existing_camping_booking(@stay)
      if camping
        camping.update!(
          firstname:   @draft.first_name,
          lastname:    @draft.last_name,
          phone:       @draft.phone,
          group_name:  @draft.group_name,
          from_date:   @draft.arrival_date,
          to_date:     @draft.departure_date,
          people:      [draft_camping_people(@draft), 1].max,
          price_cents: price
        )
      else
        persist_camping_booking!(stay: @stay, draft: @draft, status: @stay.status, price_cents: price)
      end
    end

    def reconcile_van!
      unless draft_has_van?(@draft)
        detach_van_bookings!(@stay)
        return
      end

      price = @draft.quote.van_cents

      if draft_per_night_grid?(@draft)
        detach_van_bookings!(@stay)
        persist_van_ranges!(stay: @stay, draft: @draft, status: @stay.status, total_price_cents: price)
        return
      end

      van = existing_van_booking(@stay)
      if van
        van.update!(
          firstname:   @draft.first_name,
          lastname:    @draft.last_name,
          phone:       @draft.phone,
          group_name:  @draft.group_name,
          from_date:   @draft.arrival_date,
          to_date:     @draft.departure_date,
          vehicles:    [draft_van_vehicles(@draft), 1].max,
          price_cents: price
        )
      else
        persist_van_booking!(stay: @stay, draft: @draft, status: @stay.status, price_cents: price)
      end
    end

    # Réconcilie les HAMACS du séjour (issue #138) : reconstruction INTÉGRALE des
    # plages depuis le draft (détacher puis recréer), comme le camping en mode
    # grille. Plus de hamac au draft → tout est détaché.
    def reconcile_hamacs!
      detach_hamac_bookings!(@stay)
      return unless draft_has_hamacs?(@draft)

      persist_hamac_ranges!(
        stay: @stay, draft: @draft, status: @stay.status,
        total_price_cents: @draft.quote.hamac_cents
      )
    end

    # Réconcilie les DRAPS du séjour (epic #260, phase 2) : reconstruction
    # intégrale depuis le draft, comme les hamacs. Plus de draps au draft → tout
    # est détaché.
    def reconcile_linens!
      reconcile_linen_orders!(
        stay: @stay, draft: @draft,
        total_price_cents: @draft.quote.linen_cents
      )
    end

    def reconcile_experiences!
      desired  = desired_experience_map
      allowed  = allowed_availability_ids

      @stay.experience_bookings.active.each do |eb|
        # On ne réconcilie (annule) QUE dans le périmètre de l'utilisateur.
        next unless allowed.include?(eb.experience_availability_id)
        next if desired.key?(eb.experience_availability_id)
        eb.update!(status: "cancelled")
      end

      # Deux fois la même activité à la même heure reste possible : chaque ligne
      # retrouve la sienne, dans l'ordre où `DraftReconstructor` les a données.
      desired.each do |availability_id, entries|
        booked = @stay.experience_bookings.active.where(experience_availability_id: availability_id).order(:id).to_a
        entries.each do |entry|
          save_activity!(booked.shift || @stay.experience_bookings.new(experience_availability_id: availability_id), entry)
        end
        booked.each { |eb| eb.update!(status: "cancelled") }
      end
      add_new_activities!
    end

    # Les activités ajoutées au jour et à l'heure convenus avec le porteur, sans
    # créneau ouvert d'avance (Michael, 2026-12-30).
    def add_new_activities!
      experiences = Experience.for_user(@user)
      Array(@draft.experiences).each do |entry|
        next if entry[:availability_id].present? || entry[:date].nil? || entry[:participants].to_i < 1

        experience = experiences.find_by(id: entry[:id])
        next if experience.nil?

        slot = Activities::GroupSlot.find_or_create!(experience: experience, date: entry[:date], starts_at: entry[:starts_at],
                                                     participants: entry[:participants])
        save_activity!(@stay.experience_bookings.new(experience_availability: slot), entry)
      end
    end

    # Le formulaire confirme une activité, il n'en déconfirme jamais une. L'équipe
    # passe outre la capacité en connaissance de cause (2026-08-21).
    def save_activity!(booking, entry)
      booking.assign_attributes(participants: entry[:participants], capacity_override: true)
      booking.status ||= "pending"
      confirming = booking.pending? && entry[:status] == "confirmed"
      booking.status = "confirmed" if confirming
      booking.save!
      @confirmed_activities << booking if confirming
    end

    def desired_experience_map
      allowed = allowed_availability_ids
      Array(@draft.experiences).each_with_object({}) do |entry, memo|
        aid = entry[:availability_id].to_i
        next if aid < 1 || entry[:participants].to_i < 1
        next unless allowed.include?(aid)
        (memo[aid] ||= []) << entry
      end
    end

    def allowed_availability_ids
      @allowed_availability_ids ||= ExperienceAvailability.for_user(@user).pluck(:id).to_set
    end

    def stay_status
      Stay::STATUSES_ADMIN_CREATABLE.include?(@requested_status) ? @requested_status : @stay.status
    end

    # Canal du Stay : on ne change la source QUE si l'admin en fournit une valide
    # (`SOURCES`). Sinon on préserve celle d'origine — ne jamais écraser en
    # silence l'attribution d'un séjour issu d'un canal automatique.
    def stay_source
      Stay::SOURCES.include?(@requested_source) ? @requested_source : @stay.source
    end

    # Attribution OTA à propager au Booking. Priorité au choix admin ; à défaut,
    # on préserve la valeur courante (`current`) plutôt que de la réinitialiser.
    def booking_platform(current = nil)
      @requested_platform.presence || current || "web"
    end

    def raise_invalid(message)
      raise Invalid, message
    end
  end
end
