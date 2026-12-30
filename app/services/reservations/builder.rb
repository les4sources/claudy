module Reservations
  # Commit d'un Draft /reservation en données persistées (B2C natif, Q5).
  #
  # Crée, dans une transaction :
  #   - un Customer upserté par email lowercase (logique tranche 1, AC-T2-18) ;
  #   - un Stay `source: "reservation"`, `status: "pending"` — JAMAIS auto-confirm
  #     (Q5 / AC-T2-19) : la confirmation reste une action manuelle de Malau ;
  #   - un Booking porteur du contact + du prix (item du Stay via StayItem) qui
  #     réutilise toute l'infra Stripe/webhook de la tranche 1 (AC-T2-20) ;
  #   - un Payment `pending` du montant de l'acompte (50 % par défaut), dont l'id
  #     sert de client_reference_id à Stripe Checkout.
  #
  # Le supplément chien est plafonné à un seul chien (Q2) : un draft avec
  # plusieurs chiens est marqué pour traitement manuel (note interne) et ne
  # facture jamais N × 50 € (AC-T2-09b / AC-T2-15).
  class Builder < ServiceBase
    include SpaceComposition
    include CampingComposition
    # Hamacs (issue #138) : persistés dans TOUS les canaux, comme camping/van.
    include HamacComposition
    include LinenComposition
    include MealComposition
    include TerraceComposition
    include ExtraLodgingComposition
    # Reservations de chambres de l'hébergement (epic #66, Phase 6) : on réutilise
    # `build_reservations` + `get_rooms` du concern Bookable — SOURCE UNIQUE
    # partagée avec Bookings::CreateService — plutôt que de dupliquer la logique.
    # On n'appelle PAS `available?` du concern (le Builder fait sa propre
    # validation de dispo, avec force-dispo admin) ni `set_tier`/`set_price` (le
    # prix du Booking d'occupation est piloté par le devis, Phase 3 — intact).
    include Bookable

    class DraftInvalid < StandardError; end

    # Préfixe de la demande d'activités du client dans la note interne du séjour.
    ACTIVITIES_NOTE_PREFIX = "Activités qui intéressent le groupe : ".freeze

    attr_reader :draft, :stay, :customer, :booking, :space_booking,
                :camping_booking, :van_booking, :hamac_bookings, :payment,
                :availability_warning, :space_warning

    # Mode admin (epic #66, Phase 1) : le CRUD Séjour admin réutilise ce moteur
    # SANS jamais passer par Stripe. Les options `admin`/`status`/`source`/
    # `skip_availability` n'affectent QUE le canal admin ; le funnel public
    # (`admin: false`) garde exactement le comportement historique.
    #
    #   - admin: true           → ne crée AUCUN Payment (le solde se règle après,
    #                             via la page client /sejour/:token) ; c'est aussi
    #                             au contrôleur de NE PAS envoyer d'email client.
    #   - status:               → statut du Stay à la création (`pending`/`confirmed`),
    #                             au choix de l'admin. Défaut : `pending` (jamais
    #                             d'auto-confirm côté public — Q5/AC-T2-19).
    #   - source:               → canal d'attribution du Stay. Défaut `reservation`
    #                             (public) ; l'admin passe `manual`.
    #   - skip_availability:    → force la disponibilité : la dispo reste VÉRIFIÉE
    #                             (le veto Grand-Duc de `Lodging#available_between?`
    #                             fait foi) mais l'indisponibilité n'échoue plus —
    #                             elle est exposée via `availability_warning`
    #                             (surbooking / saisie a posteriori autorisés).
    # `price_override_cents` / `platform` (epic #81, Phase 3) : prix libre imposé
    # et attribution OTA — RÉSERVÉS au canal admin. Ignorés hors `admin: true`,
    # même sur param forgé (le funnel public ne les expose jamais).
    def initialize(draft:, deposit_rate: Pricing::Catalog.default_deposit_rate,
                   admin: false, status: nil, source: nil, skip_availability: false,
                   price_override_cents: nil, platform: nil,
                   create_initial_payment: false, initial_payment_amount_cents: nil)
      @draft = draft
      @deposit_rate = deposit_rate
      @admin = admin
      @requested_status = status
      @requested_source = source
      @skip_availability = skip_availability
      @requested_price_override_cents = price_override_cents
      @requested_platform = platform
      # Paiement initial en attente (canal admin uniquement, refonte 2026-07-22).
      # Depuis l'issue #215, c'est le SEUL paiement que le Builder crée : le
      # funnel public n'en crée plus aucun.
      @create_initial_payment = create_initial_payment
      @requested_initial_payment_amount_cents = initial_payment_amount_cents
      @report_errors = true
    end

    def run
      run!
      true
    rescue DraftInvalid, ServiceError => e
      set_error_message(e.message)
      false
    rescue => e
      Sentry.capture_exception(e)
      set_error_message("Une erreur est survenue lors de l'enregistrement de votre réservation.")
      false
    end

    def run!
      # Terrasse = ADMIN uniquement (décision Michael 2026-07-20). Hors admin, on
      # NEUTRALISE tout param `terrasses` forgé AVANT le devis : il ne doit ni être
      # facturé, ni gonfler le total/acompte, ni être persisté (miroir de
      # `admin_price_override`, ignoré côté public même sur param forgé).
      draft.terrasses = [] unless @admin
      validate_draft!
      quote = draft.quote(deposit_rate: @deposit_rate)

      ActiveRecord::Base.transaction do
        @customer = upsert_customer!
        # Stay-first (epic #26, Phase 2) : le Booking n'est plus l'ancre de
        # paiement, c'est une OCCUPATION d'hébergement — il bloque le calendrier
        # via lodging_id + dates. Un séjour sans hébergement (camping, espaces)
        # n'en crée donc plus : le « Booking fantôme » disparaît.
        @booking = draft.lodging.present? ? build_booking!(quote) : nil
        # Occupation d'hébergement room-based (epic #66, Phase 6) : le Booking
        # `lodging_id` + dates NE SUFFIT PAS — sans Reservation par chambre le
        # séjour est invisible au calendrier (rendu par chambre, Phase 4) et le
        # veto `Lodging#available_between?` (qui compte les Reservation confirmées)
        # ne se pose jamais → surbooking silencieux. On crée donc les Reservation
        # dans TOUS les canaux (admin ET funnel public natif), aligné sur
        # `Bookings::CreateService`. Le veto reste piloté par le statut confirmed.
        build_lodging_reservations! if @booking
        # Assiette de l'acompte (epic #55, Phase 1) : l'acompte EXCLUT toujours
        # les activités — on ne demande pas d'avance sur des créneaux pas encore
        # validés par le porteur (Phase 2). Le TOTAL PRÉVU du Stay, lui, agrège
        # l'hébergement/espaces + les activités `pending` créées ci-dessous
        # (sémantique `total_amount_cents` du modèle Stay). Le solde des activités
        # partira au paiement du solde (Phase 3), une fois le porteur validé.
        @stay = Stay.create!(
          customer: @customer,
          source: stay_source,
          status: stay_status,
          arrival_date: draft.arrival_date,
          departure_date: draft.departure_date,
          arrival_time: draft.arrival_time,
          departure_time: draft.departure_time,
          # Catégorie de séjour (Michael 2026-07-21) — portée par le draft
          # (funnel public ET form admin), posée telle quelle. nil accepté.
          category: draft.category,
          # Apporteur (Michael, 2026-10-18) : `?ref=semisto` à l'entrée du
          # funnel. Le form admin ne le porte pas : nil hors funnel public.
          referral: draft.referral,
          # Chiens (2026-10-12) : gardés pour que la réouverture du séjour
          # retrouve le supplément au lieu de le perdre.
          dogs_count: draft.dogs_count.to_i,
          # Personnes du séjour, avec ou sans nuitée (Michael, 2026-12-22).
          adults: draft.adults.to_i.positive? ? draft.adults : nil,
          children: draft.children.to_i.positive? ? draft.children : nil,
          linen_included: draft.linen_included,
          total_amount_cents: quote.total_excluding_experiences_cents,
          # Prix imposé (epic #81, Phase 3) : persisté d'entrée. `total_amount_cents`
          # est réaligné juste après (voir plus bas) pour que le total reflète
          # l'override dès la création, sans attendre un recompute.
          price_override_cents: admin_price_override,
          # Note interne = texte riche depuis l'issue #313 (`has_rich_text`).
          internal_notes: internal_notes,
          # « Besoin d'une facture ? » coché dans le funnel : le séjour entre
          # directement dans la file « facture à fournir » (Invoicing::Queue).
          invoice_status: (Invoicing::Queue::REQUESTED if invoice_requested?)
        )
        @stay.stay_items.create!(bookable: @booking) if @booking
        # Tiny house en plus du gîte (Michael, 2026-12-22) : son propre Booking.
        if draft.extra_lodging
          persist_extra_lodging!(stay: @stay, draft: draft, status: stay_status, platform: booking_platform,
                                 price_cents: quote.extra_lodging_cents)
        end
        # Espaces (epic #66, Phase 2) : les salles / cuisine pro choisies
        # deviennent un SpaceBooking + StayItem, MÊME sans hébergement (séjour
        # « espaces seuls »). Sa part de prix vient du devis (`spaces_cents`) —
        # l'hébergement porte `lodging_bundle_cents`, donc aucun double-compte.
        @space_booking = build_space_booking_for!(@stay, quote)
        # Camping / van / repas (epic #66, Phase 3 ; alignement public issue #79) —
        # PERSISTÉS DANS TOUS LES CANAUX. Chacun devient son propre modèle et le
        # Booking d'hébergement porte `lodging_only_cents` (extraction SANS
        # double-compte, cf. `lodging_price_cents`). Ce n'est qu'une RE-VENTILATION :
        # le TOTAL du séjour et l'ACOMPTE restent identiques à avant (invariant #79),
        # car ils dérivent du devis (`quote`), inchangé par cette ventilation.
        @camping_booking = build_camping_booking_for!(@stay, quote)
        @van_booking     = build_van_booking_for!(@stay, quote)
        # Hamacs (issue #138) : jusqu'ici devis-only, donc invisibles du séjour et
        # sur-louables. Persistés désormais dans TOUS les canaux, une réservation
        # par plage contiguë ; leur part (`quote.hamac_cents`) est extraite de
        # `lodging_only_cents` — aucun double-compte, total du séjour inchangé.
        @hamac_bookings  = build_hamac_bookings_for!(@stay, quote)
        # Draps (epic #260, phase 2) : option facturée par LIT, persistée en
        # `LinenOrder` rattachés au séjour. Leur part (`quote.linen_cents`) est
        # extraite de `lodging_only_cents` — aucun double-compte.
        @linen_orders = build_linen_orders_for!(@stay, quote)
        create_meal_orders!(@stay, draft)
        # Terrasse (décision Michael 2026-07-20) : ADMIN UNIQUEMENT. Une occupation
        # `CampingBooking` de `kind: "terrasse"` par JOUR. Ignorée hors admin, même
        # sur param forgé (comme `price_override_cents`) — le funnel public ne
        # l'expose jamais. Sa part de prix vient du devis (`quote.terrace_cents`).
        build_terrace_bookings_for!(@stay) if terrace_enabled?
        # Sélections d'activités du funnel (epic #55, Phase 4) : chaque créneau
        # choisi devient un ExperienceBooking `pending` rattaché au Stay — de la
        # MÊME nature que ceux du rail email, donc soumis à la validation porteur.
        # On réintègre leur montant au total prévu (mais JAMAIS à l'acompte).
        experiences_total = create_experience_bookings!(@stay)
        # Total du séjour : le prix imposé (epic #81) PRIME sur le devis. Sinon,
        # comportement historique — devis hors activités + activités créées.
        if admin_price_override.present?
          @stay.update!(total_amount_cents: admin_price_override)
        elsif experiences_total.positive?
          @stay.update!(total_amount_cents: quote.total_excluding_experiences_cents + experiences_total)
        end
        # Canal PUBLIC (issue #215, 2026-08-31) : plus AUCUN paiement à la
        # soumission. On inverse l'ordre — le client déposait un acompte avant
        # que qui que ce soit aux 4 Sources ait regardé sa demande, alors que le
        # séjour reste `pending` et que l'équipe peut devoir refuser, décaler ou
        # réajuster. L'acompte est désormais créé par `Stays::PreConfirmer`, à la
        # pré-confirmation manuelle du Pôle Accueil.
        #
        # Canal admin (epic #66) : AUCUN paiement automatique — le solde se règle
        # après coup depuis la page client /sejour/:token. Exception (refonte
        # 2026-07-22) : si l'admin a coché « Créer un paiement initial en attente »,
        # on crée UN Payment `pending` du montant saisi (prérempli à l'acompte).
        @payment = build_initial_payment!(quote) if @admin && @create_initial_payment
      end
      # Séjour activités-seules / repas-seuls SANS dates saisies (issue #80) :
      # dériver arrivée/départ de l'élément présent. `recompute_aggregates!`
      # redonne le MÊME total (bookables + activités actives + repas) — invariant
      # préservé — et ne touche pas aux dates s'il n'y a rien à dériver.
      @stay.recompute_aggregates! if @stay.arrival_date.blank? && @stay.bookables.empty?
      # Espaces DEVISÉS mais non persistables (aucune `Space` correspondante) :
      # on ne les perd pas en silence — le contrôleur admin remonte l'avertissement.
      @space_warning = unresolved_space_warning(draft)
      true
    end

    # Devis courant (source unique UI + email — AC-T2-17).
    def quote
      @quote ||= draft.quote(deposit_rate: @deposit_rate)
    end

    def multi_dogs?
      draft.dogs_count.to_i > 1
    end

    private

    # Un séjour doit porter des dates valides et AU MOINS un élément réservé
    # (sauf le séjour vide de l'admin, cf. plus bas) — mais plus forcément un hébergement (epic #26, Phase 2) : un séjour camping
    # ou espaces seuls est légitime, et c'est justement lui qui ne doit plus
    # produire de Booking fantôme.
    def validate_draft!
      # Nuits requises UNIQUEMENT pour les réservables à la nuit (hébergement,
      # camping, van, hamac). Les compositions sans nuitée — location d'espace en
      # journée sèche (0 nuit), activités seules, repas seuls — sont légitimes
      # (issue #80) : elles portent leurs propres dates (espace/activité/repas).
      raise_invalid("Veuillez choisir des dates valides.") if requires_nights? && draft.nights < 1
      # Séjour VIDE (Michael, 2026-10-19) : en admin, l'équipe ouvre le séjour
      # dès le premier contact, avant d'en connaître la composition. Il ne lui
      # faut alors que des dates (le séjour n'a rien d'autre pour se situer).
      # Le funnel public, lui, exige toujours quelque chose à réserver.
      unless bookable_content?
        unless @admin
          raise_invalid(PublicFoodOffer.visible? ? "Veuillez choisir un hébergement, un espace, une activité ou un repas." : "Veuillez choisir un hébergement, un espace ou une activité.")
        end
        raise_invalid("Veuillez choisir les dates du séjour.") unless empty_stay_dates?(draft)
      end
      raise_invalid("Veuillez indiquer si vous venez avec un animal (champ obligatoire).") if draft.dogs_count.nil?
      # Identité du contact. Au funnel PUBLIC, le prénom reste obligatoire : c'est
      # ainsi qu'on s'adresse au client, et le formulaire ne connaît que des
      # particuliers. En ADMIN, l'identité est celle de la FICHE client — une
      # organisation (« École de Godinne ») n'a ni prénom ni nom, et l'équipe ne
      # doit pas inventer un prénom pour satisfaire le formulaire. On exige donc
      # seulement que le séjour soit rattachable à quelqu'un.
      if @admin
        raise_invalid("Veuillez préciser un client (prénom, nom, organisation ou email).") unless admin_contact_identified?
        raise_invalid(Reservations::Draft::ORGANIZATION_NAME_MISSING) if draft.organization_name_missing?
      elsif draft.first_name.blank?
        raise_invalid("Veuillez préciser votre prénom.")
      end
      # Email OBLIGATOIRE au funnel public (issue #232) : c'est le seul canal par
      # lequel on joint un client qui réserve en ligne. En admin, il devient
      # facultatif — mais un email SAISI et mal formé reste refusé, sans quoi une
      # coquille se transformerait en client silencieux.
      if @admin
        if draft.email.present? && !Customer.exploitable_email?(draft.email)
          raise_invalid("Veuillez préciser une adresse email valide.")
        end
      elsif !Customer.exploitable_email?(draft.email)
        raise_invalid("Veuillez préciser une adresse email valide.")
      end
      # Mode chambres seules (epic #81, Phase 5) : au moins une chambre doit être
      # cochée, sinon il n'y a rien à réserver (on ne retombe pas sur le gîte
      # entier en silence).
      if draft.lodging.present? && draft.rooms_mode? && draft.room_ids.blank?
        raise_invalid("Veuillez sélectionner au moins une chambre pour une réservation de chambres seules.")
      end
      # Revue Forge F1 : room_ids fournis mais tous étrangers au gîte (params
      # forgés) → sans ce garde-fou, Booking créé avec ZÉRO Reservation
      # (occupation fantôme, invisible du calendrier, aucun veto).
      if draft.lodging.present? && draft.rooms_mode? && draft.room_ids.present? &&
         draft.lodging.rooms.where(id: draft.room_ids).none?
        raise_invalid("Les chambres sélectionnées n'appartiennent pas à cet hébergement.")
      end
      if draft.lodging.present? && !lodging_available?
        # Force-dispo admin (epic #66) : on n'échoue pas, on consigne un
        # avertissement que le contrôleur remonte à l'admin. Hors force, le
        # comportement historique tient (l'indisponibilité bloque la création).
        if @skip_availability
          @availability_warning =
            "Ces dates ne sont plus disponibles pour #{draft.lodging.name} — " \
            "séjour enregistré en forçant la disponibilité (surbooking / saisie a posteriori)."
        else
          raise_invalid("Ces dates ne sont plus disponibles pour cet hébergement.")
        end
      end
      check_extra_lodging!
      check_weekend_night_rule!
      check_space_availability!
      check_outdoor_capacity!
      check_hamac_stock!
    end

    # Même règle que le gîte : l'indisponibilité bloque, sauf forçage admin.
    def check_extra_lodging!
      return if draft.extra_lodging.nil? ||
                draft.extra_lodging.available_between?(draft.arrival_date, draft.departure_date)

      name = draft.extra_lodging.name
      raise_invalid("#{name} : ces dates ne sont plus disponibles.") unless @skip_availability

      message = "Ces dates ne sont plus disponibles pour #{name} : séjour enregistré en forçant la disponibilité."
      @availability_warning = [@availability_warning, message].compact.join(" ")
    end

    # Client identifié côté admin : soit une fiche existante désignée par le
    # `<select>`, soit assez de matière pour en créer une identifiable
    # (cf. `Customer#identifiable`).
    def admin_contact_identified?
      return true if draft.customer_id.present?
      [draft.first_name, draft.last_name, draft.organization_name, draft.email].any?(&:present?)
    end

    # Nuit de week-end SEULE (epic #260, décision 3). La règle, son périmètre et
    # son message vivent dans `Reservations::WeekendNightRule` — le funnel dit
    # exactement la même chose au même moment.
    #
    # En ADMIN, elle n'est qu'un AVERTISSEMENT : Malau saisit ce qu'elle a
    # accepté au téléphone, et l'app n'a pas à lui interdire son exception.
    def check_weekend_night_rule!
      message = Reservations::WeekendNightRule.message_for(draft)
      return if message.nil?

      if @admin
        @availability_warning = [@availability_warning, message].compact.join(" ")
      else
        raise_invalid(message)
      end
    end

    # Stock hamacs (issue #138) : vérifié dans TOUS les canaux — contrairement au
    # camping/van (admin only), le funnel public PERSISTE les hamacs, donc il peut
    # sur-louer. Stock non renseigné sur le `RentalItem` → aucune limite.
    def check_hamac_stock!
      message = hamac_stock_message(draft)
      return if message.nil?

      if @skip_availability
        @availability_warning =
          [@availability_warning,
           "#{message} — séjour enregistré en forçant la disponibilité."].compact.join(" ")
      else
        raise_invalid(message)
      end
    end

    # Dispo de l'hébergement : sur les chambres cochées en mode "rooms" (epic #81,
    # Phase 5), sur le gîte entier sinon. Source unique de vérité (veto Grand-Duc /
    # chambres partagées inclus).
    def lodging_available?
      if draft.rooms_mode?
        draft.lodging.rooms_available_between?(draft.room_ids, draft.arrival_date, draft.departure_date)
      else
        draft.lodging.available_between?(draft.arrival_date, draft.departure_date)
      end
    end

    # Camping / van : capacité GLOBALE du domaine (epic #66, Phase 3). Vérifiée
    # UNIQUEMENT côté admin — le funnel public ne persiste pas ces réservables et
    # garde son comportement historique. Même logique de force que l'hébergement.
    def check_outdoor_capacity!
      return unless @admin
      # Grille par nuit → capacité vérifiée nuit par nuit (chaque plage contre SA
      # demande) ; sinon repli pleine-fenêtre historique.
      messages =
        if draft_per_night_grid?(draft)
          [camping_grid_capacity_message(draft), van_grid_capacity_message(draft)].compact
        else
          [camping_capacity_message(draft), van_capacity_message(draft)].compact
        end
      return if messages.empty?

      if @skip_availability
        forced = messages.map { |m| "#{m} — séjour enregistré en forçant la disponibilité." }
        @availability_warning = [@availability_warning, *forced].compact.join(" ")
      else
        raise_invalid(messages.join(" "))
      end
    end

    # Dispo espaces CAPACITY-AWARE (`Space#available_on?`, source unique). Hors
    # force, un espace déjà plein bloque ; en force-dispo admin, on consigne un
    # avertissement (surbooking / saisie a posteriori) sans échouer — comme pour
    # l'hébergement.
    def check_space_availability!
      conflicts = space_availability_conflicts(space_reservation_specs(draft), category: draft.category)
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

    def bookable_content?
      draft.lodging.present? ||
        draft.campings.any? ||
        draft.vans.any? ||
        draft.hamacs.any? ||
        draft_has_spaces?(draft) ||
        draft.bookable_experiences? ||
        draft_has_meals?(draft) ||
        (terrace_enabled? && draft_has_terrace?(draft))
    end

    # Dates d'un séjour vide : arrivée et départ, le départ pas avant l'arrivée
    # (une journée sèche = même jour).
    def empty_stay_dates?(draft)
      draft.arrival_date.present? && draft.departure_date.present? &&
        draft.departure_date >= draft.arrival_date
    end

    # Terrasse activée : ADMIN uniquement (jamais le funnel public, même sur param
    # forgé — miroir de `admin_price_override`).
    def terrace_enabled?
      @admin && draft_has_terrace?(draft)
    end

    # Crée les CampingBooking terrasse (un par jour) du séjour. No-op si aucune
    # entrée exploitable. Retourne les occupations créées.
    def build_terrace_bookings_for!(stay)
      persist_terrace_bookings!(stay: stay, draft: draft, status: stay_status)
    end

    # Réservables facturés À LA NUIT : ils exigent au moins une nuit. Les espaces
    # (forfait date+période), activités et repas n'en exigent pas (issue #80).
    def requires_nights?
      draft.lodging.present? || draft.campings.any? || draft.vans.any? || draft.hamacs.any?
    end

    # Crée le SpaceBooking (+ StayItem) du séjour depuis les espaces du draft.
    # No-op si aucun espace résolu. La dispo capacity-aware a déjà été vérifiée
    # (ou forcée) dans `validate_draft!`. Retourne le SpaceBooking ou nil.
    def build_space_booking_for!(stay, quote)
      specs = space_reservation_specs(draft)
      return nil if specs.empty?

      persist_space_booking!(
        stay:        stay,
        draft:       draft,
        specs:       specs,
        status:      stay_status,
        price_cents: quote.spaces_cents
      )
    end

    # Camping (epic #66, Phase 3) : no-op si aucune personne demandée. Sa part de
    # prix vient du devis (`camping_cents`). Retourne le CampingBooking ou nil.
    # Grille par nuit (funnel public natif + form admin parité) → une plage
    # persistée par tranche contiguë (issue « camping/van une nuit du séjour »,
    # Michael 2026-07-20). REPLI inchangé sur la représentation pleine-fenêtre
    # (`campings: [{people, nights}]`) quand la grille est absente (rétrocompat
    # emails legacy / admin historique). `@camping_booking` reste la 1re plage
    # pour la compatibilité de l'accesseur (aucun consommateur ne suppose l'unicité).
    def build_camping_booking_for!(stay, quote)
      return nil unless draft_has_camping?(draft)

      if draft_per_night_grid?(draft)
        persist_camping_ranges!(
          stay: stay, draft: draft, status: stay_status,
          total_price_cents: quote.camping_cents
        ).first
      else
        persist_camping_booking!(
          stay:        stay,
          draft:       draft,
          status:      stay_status,
          price_cents: quote.camping_cents
        )
      end
    end

    def build_van_booking_for!(stay, quote)
      return nil unless draft_has_van?(draft)

      if draft_per_night_grid?(draft)
        persist_van_ranges!(
          stay: stay, draft: draft, status: stay_status,
          total_price_cents: quote.van_cents
        ).first
      else
        persist_van_booking!(
          stay:        stay,
          draft:       draft,
          status:      stay_status,
          price_cents: quote.van_cents
        )
      end
    end

    # Hamacs (issue #138) : no-op si le draft n'en porte aucun. Une `HamacBooking`
    # par plage contiguë et par type ; leur part de prix vient du devis
    # (`hamac_cents`), ventilée exactement sur les plages.
    def build_hamac_bookings_for!(stay, quote)
      return [] unless draft_has_hamacs?(draft)

      persist_hamac_ranges!(
        stay: stay, draft: draft, status: stay_status,
        total_price_cents: quote.hamac_cents
      )
    end

    # Draps (epic #260, phase 2) : no-op si le draft n'en porte aucun. Une ligne
    # par TYPE de lit ; leur part de prix vient du devis (`linen_cents`),
    # ventilée exactement sur les lignes.
    def build_linen_orders_for!(stay, quote)
      return [] unless draft_has_linens?(draft)

      persist_linen_orders!(stay: stay, draft: draft, total_price_cents: quote.linen_cents)
    end

    # Identité du client : `customer_id` d'abord, email ensuite, JAMAIS de
    # recherche par email vide (issue #232). Un `Customer.where(email: nil)`
    # renverrait le premier client sans email de la base et agglomérerait tous
    # les séjours saisis sans email sur la même personne.
    def upsert_customer!
      customer = find_customer_by_id
      return update_existing_customer!(customer) if customer

      email = Customer.normalize_email(draft.email)
      customer = if email.present?
                   Customer.where(email: email).first_or_initialize
                 else
                   Customer.new
                 end
      customer.email = email # défensif : garantit l'email même si first_or_initialize ne le porte pas
      customer.first_name = draft.first_name if customer.first_name.blank?
      customer.last_name = draft.last_name if customer.last_name.blank?
      customer.phone = draft.phone if customer.phone.blank?
      # Type de client + nom d'organisation (form admin, addendum) : posés
      # UNIQUEMENT à la création d'un nouveau client — on ne bascule jamais en
      # silence un client existant particulier ↔ organisation.
      if customer.new_record?
        customer.customer_type = draft.customer_type if draft.customer_type.present?
        customer.organization_name = draft.organization_name if draft.organization_name.present?
      end
      fill_billing_details(customer)
      customer.save!
      customer
    end

    # Client EXISTANT désigné par le formulaire admin. Le funnel public ne porte
    # jamais `customer_id` : il n'a aucun moyen de désigner une fiche.
    def find_customer_by_id
      return nil unless @admin
      return nil if draft.customer_id.blank?

      Customer.find_by(id: draft.customer_id)
    end

    # Un client choisi est un client qu'on complète, jamais qu'on écrase : on ne
    # remplit que les champs encore vides, comme pour un client retrouvé par
    # email.
    def update_existing_customer!(customer)
      customer.first_name = draft.first_name if customer.first_name.blank?
      customer.last_name  = draft.last_name  if customer.last_name.blank?
      customer.phone      = draft.phone      if customer.phone.blank?
      fill_billing_details(customer)
      customer.save! if customer.changed?
      customer
    end

    # Persiste les sélections de créneau du draft (epic #55, Phase 4) en
    # `ExperienceBooking` `pending`, dans la transaction courante. Chaque entrée
    # porte `availability_id` = `ExperienceAvailability` (créneau daté, NOT NULL)
    # et `participants`. Les entrées sans créneau (ancienne forme
    # `experiences: [{id, participants}]`, rétrocompat / pricing) sont ignorées :
    # un ExperienceBooking exige un créneau. Seule l'équipe (`admin`) peut poser
    # une activité au jour et à l'heure convenus (`Activities::GroupSlot`), et
    # la donner déjà confirmée. Retourne la somme des montants TVAC
    # des activités créées, pour réintégration au total prévu du Stay.
    def create_experience_bookings!(stay)
      Array(draft.experiences).sum(0) do |entry|
        participants = entry[:participants].to_i
        avail_id     = entry[:availability_id].presence || (group_slot_id!(entry) if @admin && participants.positive?)
        next 0 if avail_id.blank? || participants < 1

        booking = ExperienceBooking.new(
          stay_id: stay.id,
          experience_availability_id: avail_id,
          participants: participants,
          status: @admin && entry[:status] == "confirmed" ? "confirmed" : "pending",
          capacity_override: @admin
        )

        # Le créneau a pu se remplir entre l'étape « Activités » et le paiement.
        # On ne fait PAS échouer le séjour pour autant : l'hébergement est le
        # cœur de la réservation, l'activité l'accessoire, et elle ne pèse rien
        # dans l'acompte (calculé hors activités). Le séjour se crée sans elle et
        # la perte est tracée — mieux qu'une erreur en pleine page de paiement.
        unless booking.save
          Rails.logger.warn(
            "[Reservations::Builder] activité écartée (créneau #{avail_id}, " \
            "#{participants} pers, stay #{stay.id}) : #{booking.errors.full_messages.to_sentence}"
          )
          next 0
        end

        booking.price_cents
      end
    end

    def group_slot_id!(entry)
      experience = Experience.find_by(id: entry[:id])
      return if experience.nil? || entry[:date].nil?

      Activities::GroupSlot.find_or_create!(experience: experience, date: entry[:date], starts_at: entry[:starts_at],
                                            participants: entry[:participants]).id
    end

    def build_booking!(quote)
      booking = Booking.new(
        firstname: draft.first_name,
        lastname: draft.last_name,
        email: Customer.normalize_email(draft.email),
        phone: draft.phone,
        group_name: draft.group_name,
        from_date: draft.arrival_date,
        to_date: draft.departure_date,
        adults: [draft.adults, 1].max,
        children: draft.children.to_i,
        status: stay_status,
        payment_status: "pending",
        platform: booking_platform,
        # Gîte occupé : la lodging DÉRIVÉE (`draft.lodging`) — vaut le `lodging_id`
        # du select comme la 1re nuit de la grille `lodging_night_ids` (parité
        # funnel). Sans ça, une occupation posée uniquement par la grille portait
        # `lodging_id` nil → DraftReconstructor ne pouvait plus rebâtir la grille.
        lodging_id: draft.lodging.id,
        # Prix de l'occupation d'hébergement = hébergement PUR (`lodging_only_cents`),
        # dans TOUS les canaux (issue #79) : camping / van / repas sont extraits sur
        # leurs propres modèles. Invariant : Booking + SpaceBooking + CampingBooking
        # + VanBooking + MealOrder(s) + ExperienceBooking(s) == total du séjour.
        price_cents: lodging_price_cents(quote),
        shown_price_cents: lodging_price_cents(quote)
      )
      # booking_type (epic #66, Phase 6 ; chambres seules epic #81, Phase 5) :
      # attr_accessor NON persisté. En mode "rooms" l'occupation ne vise qu'un
      # sous-ensemble de chambres du gîte (cf. `reservation_rooms`) ; sinon le
      # gîte entier. On CONSERVE `lodging_id` dans les deux modes (contrairement
      # au canal Booking direct qui le retire) : le séjour garde ainsi la
      # référence du gîte (préremplissage édition, devis, entanglement).
      booking.booking_type = draft.rooms_mode? ? "rooms" : "lodging"
      booking.generate_token
      booking.save!
      booking
    end

    # Crée les Reservation {booking, room, date} de l'occupation d'hébergement :
    # une par chambre du lodging (`get_rooms` → `lodging.rooms`) et par nuit sur
    # [arrivée, départ) (`build_reservations`, concern Bookable). C'est ce qui rend
    # le séjour VISIBLE au calendrier (dès `pending`) et, une fois `confirmed`, pose
    # le veto de `Lodging#available_between?`. Aucune écriture de prix/tier ici :
    # l'invariant de prix (Phase 3) est préservé. Idempotent : no-op si le Booking
    # porte déjà des Reservation (rejeu de run! sur un booking déjà peuplé).
    def build_lodging_reservations!
      return if @booking.reservations.any?
      rooms = reservation_rooms
      return if rooms.blank?
      build_reservations(rooms)
      @booking.save!
    end

    # Chambres à réserver pour l'occupation d'hébergement. En mode "rooms" (epic
    # #81, Phase 5) : le SOUS-ENSEMBLE coché, borné aux chambres du gîte
    # (anti-injection cross-gîte). Sinon : toutes les chambres du gîte (== ce que
    # `get_rooms` renvoie en mode lodging — comportement historique inchangé).
    def reservation_rooms
      return Room.none if draft.lodging.blank?
      if draft.rooms_mode?
        draft.lodging.rooms.where(id: draft.room_ids)
      else
        draft.lodging.rooms
      end
    end

    # Part de prix portée par le Booking d'hébergement : hébergement PUR dans tous
    # les canaux (issue #79) — camping/van/repas vivent sur leurs propres modèles.
    def lodging_price_cents(quote)
      quote.lodging_only_cents
    end

    # Paiement initial admin (refonte 2026-07-22) : Payment `pending` rattaché au
    # séjour. Montant = celui saisi au form (déjà converti en cents par le
    # contrôleur), à défaut l'acompte du devis. No-op si le montant effectif est
    # nul/négatif (`Payment` exige un montant > 0) — on ne crée jamais un paiement
    # vide. Aucun appel Stripe : c'est une trace de solde attendu, réglée ensuite.
    def build_initial_payment!(quote)
      amount = @requested_initial_payment_amount_cents.presence || quote.deposit_cents
      return nil if amount.to_i <= 0

      Payment.create!(
        booking: @booking,
        stay: @stay,
        amount_cents: amount,
        status: "pending",
        payment_method: "card"
      )
    end

    # Statut du Stay (et du Booking d'occupation) à la création. Le public reste
    # sur `pending` (jamais d'auto-confirm — Q5) ; l'admin choisit explicitement.
    def stay_status
      return "pending" unless @admin
      Stay::STATUSES_ADMIN_CREATABLE.include?(@requested_status) ? @requested_status : "pending"
    end

    def stay_source
      @requested_source.presence || "reservation"
    end

    # Prix imposé effectif : seulement en mode admin (jamais côté public, même sur
    # param forgé). nil = pas d'override → devis appliqué.
    def admin_price_override
      return nil unless @admin
      @requested_price_override_cents.presence
    end

    # Attribution OTA du Booking d'occupation (epic #81, Phase 3). Réservée à
    # l'admin ; le funnel public reste "web" (réservation directe native).
    def booking_platform
      return "web" unless @admin
      @requested_platform.presence || "web"
    end

    # Multi-chiens hors flow auto (Q2) : on consigne pour traitement manuel.
    # Note auto « multi-chiens », en HTML : la note interne du séjour est du texte
    # riche depuis l'issue #313. `nil` (et non "") quand il n'y a rien à dire, pour
    # qu'aucun enregistrement ActionText vide ne soit créé.
    #
    # Activités souhaitées (texte libre du funnel, Michael 2026-10-03) : rangées
    # ici, préfixées, tant que le module Activités n'est pas ouvert au public.
    def invoice_requested?
      draft.respond_to?(:invoice_requested) && draft.invoice_requested
    end

    # Les coordonnées de facturation complètent la fiche client, sans jamais
    # écraser ce qui y est déjà : un client qui facture une fois à son
    # employeur ne doit pas perdre son adresse habituelle. La version exacte de
    # CETTE demande vit dans la note interne du séjour.
    def fill_billing_details(customer)
      return unless invoice_requested?

      {
        organization_name: draft.billing_name,
        vat_number:        draft.billing_vat,
        address_line:      draft.billing_address,
        address_zip:       draft.billing_zip,
        address_city:      draft.billing_city,
        address_country:   draft.billing_country
      }.each do |field, value|
        customer.public_send("#{field}=", value) if customer.public_send(field).blank? && value.present?
      end
    end

    def billing_note
      vat = if draft.billing_vat.blank?
              "TVA : sans numéro de TVA (case cochée par le client)"
            else
              verdict = case draft.billing_vies_status
                        when "valid"
                          ["vérifié dans VIES", draft.billing_vies_name].compact.join(" : ")
                        when "not_applicable" then "pays hors VIES, non vérifié"
                        else "non vérifié, VIES était injoignable"
                        end
              "TVA : #{draft.billing_vat} (#{verdict})"
            end
      country = BillingCheck::COUNTRIES.fetch(draft.billing_country.to_s, draft.billing_country)
      address = [draft.billing_address, [draft.billing_zip, draft.billing_city].compact.join(" "), country]
                .compact_blank.join(", ")
      ["Facture demandée au nom de : #{draft.billing_name}", vat, "Adresse : #{address}"].join("\n")
    end

    def internal_notes
      lines = []
      lines << draft.request_note if draft.respond_to?(:request_note) && draft.request_note.present?
      if draft.dogs_count.to_i > 1
        lines << "⚠️ Demande multi-chiens (#{draft.dogs_count}) — supplément chien plafonné à 1 " \
                 "dans le flow auto, à traiter manuellement avec le client."
      end
      note = draft.respond_to?(:activities_note) ? draft.activities_note.to_s.strip : ""
      lines << "#{ACTIVITIES_NOTE_PREFIX}#{note}" if note.present?
      lines << billing_note if invoice_requested?
      return if lines.empty?

      Stays::InternalNote.to_html(lines.join("\n\n"))
    end

    def raise_invalid(message)
      raise DraftInvalid, message
    end
  end
end
