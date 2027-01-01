module Public
  # Funnel B2C natif /reservation — 3 étapes (tranche 2).
  #   1. dates   — dates du séjour + groupe + animal
  #   2. compose — composition : hébergement, espaces, camping, hamacs
  #   3. contact — coordonnées client → commit de la demande
  #
  # L'étape « activités » a sauté le 2026-09-08 (décision Michael). Elle
  # demandait au visiteur de choisir un CRÉNEAU DATÉ au moment de la demande,
  # alors que l'équipe ne planifie le calendrier des activités qu'un mois avant
  # le séjour : on faisait trancher sur une offre qui n'existait pas encore, et
  # le funnel y perdait un écran entier. Le rail email (ActivitySelections) pose
  # la question au bon moment. Le Draft et le Builder gardent leur champ
  # `experiences` — l'ADMIN réserve toujours des activités depuis la fiche.
  class ReservationsController < Public::BaseController
    # Layout dédié, pleine largeur (Michael 2026-07-29). `public_sheet` enferme
    # son contenu dans un panneau blanc de 3/4 de large : le fond sable de la
    # charte s'y retrouvait encadré de blanc, et la grille nuits × ressources
    # bridée sans raison.
    layout "funnel"

    DRAFT_SESSION_KEY = :reservation_draft
    HALL_SLOT_COUNT   = 6

    before_action :load_draft, only: %i[start dates advance_dates compose quote advance_compose contact create]
    # Lien d'apporteur (Michael, 2026-10-18) : `/reservation?ref=semisto`. Lu à
    # chaque page GET du funnel, pour qu'un lien vers n'importe quelle étape
    # compte aussi.
    before_action :capture_referral, only: %i[start dates compose contact]
    skip_before_action :verify_authenticity_token, only: %i[advance_compose]

    def start
      redirect_to public_reservation_dates_path
    end

    # Étape 1 — dates, groupe, animal.
    def dates
      prepare_dates_view
      track_funnel("funnel_dates")
    end

    # Transition étape 1 → 2. Un départ antérieur ou égal à l'arrivée re-rend
    # l'étape 1 avec une erreur, sans écrire quoi que ce soit en session : un
    # draft valide déjà présent reste intact.
    def advance_dates
      attrs     = merged_draft_params
      candidate = merge_draft(attrs)

      # Dates OBLIGATOIRES pour avancer (Michael 2026-07-23) : le HTML `required`
      # fait le gros du travail, mais un POST direct sans dates ne doit pas
      # passer non plus — toute l'étape 2 dérive des nuits du séjour.
      if candidate.arrival_date.blank? || candidate.departure_date.blank?
        @draft       = candidate
        @dates_error = "Choisissez vos dates d'arrivée et de départ pour continuer."
        prepare_dates_view
        return render :dates, status: :unprocessable_entity
      end

      if invalid_stay_dates?(candidate)
        @draft       = candidate
        @dates_error = "La date de départ doit être postérieure à la date d'arrivée."
        prepare_dates_view
        return render :dates, status: :unprocessable_entity
      end

      persist_draft(attrs)
      redirect_to public_reservation_compose_path
    end

    HALL_KIND_TO_SPACE = {
      "grande_salle" => "Grande Salle",
      "petite_salle" => "Petite Salle",
      "cuisine_pro"  => "Cuisine professionnelle"
    }.freeze

    # Étape 2 — composition du séjour + devis temps-réel.
    def compose
      @lodgings              = bookable_lodgings
      @stay_nights           = build_stay_nights
      @lodging_availability  = build_stay_availability(@lodgings, @stay_nights)
      release_incomplete_weekend_nights
      @quote                 = @draft.quote
      @cal_month             = (@draft.arrival_date&.beginning_of_month || Date.current.beginning_of_month)
      @availability_calendar = build_availability_calendar(@lodgings, month: @cal_month)
      @stay_days             = build_stay_days
    end

    # Transition étape 2 → 3 (advance depuis le Stimulus quote controller ou le
    # fallback noscript). Le draft est déjà persisté par le POST /devis à chaque
    # changement ; on reçoit ici l'ultime état de composition avant les
    # coordonnées.
    def advance_compose
      persist_draft(merged_draft_params)
      redirect_to public_reservation_contact_path
    end

    # Recalcul du panier (Turbo Frame, sans rechargement complet — AC-T2-10).
    def quote
      persist_draft(merged_draft_params, overwrite: submitted_collections)
      @lodgings = bookable_lodgings
      @quote = @draft.quote
      respond_to do |format|
        format.turbo_stream { render :quote }
        format.html { redirect_to public_reservation_compose_path }
      end
    end

    # Étape 3 — coordonnées client.
    def contact
      persist_draft(merged_draft_params)
      @quote = @draft.quote
      track_funnel("funnel_contact")
    end

    # Étape finale — commit de la DEMANDE. Plus aucun encaissement ici.
    #
    # Inversion de l'ordre (issue #215, décision Michael du 2026-08-31) : le
    # funnel n'appelle plus Stripe. Il enregistre une demande, point. Le Pôle
    # Accueil la regarde, la pré-confirme depuis la fiche séjour et c'est CETTE
    # pré-confirmation qui envoie l'acompte et son lien de paiement. Demander
    # l'argent avant tout regard humain n'avait pas de sens : le séjour reste
    # `pending` et l'équipe peut très bien devoir refuser ou ajuster.
    def create
      persist_draft(merged_draft_params, overwrite: submitted_billing_fields)
      @phone_error = !Reservations::PhoneFormat.valid?(@draft.phone)
      billing = Reservations::BillingCheck.new(@draft)
      billing_ok = billing.valid?
      @billing_errors = billing.errors
      # Numéro de TVA réécrit sous sa forme compacte, verdict VIES : la session
      # garde le draft tel que BillingCheck l'a laissé.
      session[DRAFT_SESSION_KEY] = @draft.to_h
      if @phone_error || !billing_ok
        @lodgings = bookable_lodgings
        @quote = @draft.quote
        flash.now[:alert] = @phone_error ? "Le numéro de téléphone ne semble pas valide." : "Vérifiez les coordonnées de facturation."
        return render :contact, status: :unprocessable_entity
      end

      builder = Reservations::Builder.new(draft: @draft)
      if builder.run
        # Le devis de l'étape 3, tel quel : l'email ne recalcule rien.
        ReservationMailer.confirmation_request(builder.stay, email_quote(builder.quote)).deliver_later
        # Email dédié au Pôle Accueil (décision Michael du 2026-09-08) : sejours@
        # ne recevait jusqu'ici qu'une copie cachée de l'accusé de réception
        # client — un email écrit pour le client, sur lequel on ne peut pas
        # décider. Celui-ci est écrit pour l'équipe et renvoie sur la fiche
        # séjour, seul endroit où les actions vivent.
        ReservationMailer.team_new_request(builder.stay).deliver_later
        track_funnel("funnel_request")
        clear_draft
        # Stay-first : le Booking n'existe pas pour un séjour sans hébergement
        # classique (camping/espaces seuls) — seul le Stay est garanti. Même
        # cible que le lien du mail de confirmation (/sejour/:token).
        redirect_to public_stay_path(builder.stay.token),
                    notice: "Votre demande est bien enregistrée. Notre Pôle Accueil l'examine et vous envoie une pré-confirmation par email."
      else
        @lodgings = bookable_lodgings
        @quote = @draft.quote
        flash.now[:alert] = builder.error_message(default: "Votre réservation n'a pas pu être enregistrée.")
        render :contact, status: :unprocessable_entity
      end
    end

    # Galerie photo d'un gîte, servie dans un Turbo Frame à l'ouverture de la
    # modale. Hors du draft et sans session : c'est du catalogue public.
    # Un slug inconnu rend une galerie vide plutôt qu'une erreur — l'URL est
    # publique et devinable, elle ne doit ni lever ni renseigner un curieux.
    def lodging_photos
      @lodging_name = LodgingPhotosHelper.name_for(params[:slug])
      @photos       = LodgingPhotosHelper.gallery_for(params[:slug])
      render layout: false
    end

    # Turbo Frame navigation pour le calendrier de disponibilités (1 mois par page).
    def availability_calendar
      today_month = Date.current.beginning_of_month
      max_month   = today_month >> 18
      parsed      = month_param || today_month
      @cal_month  = [[parsed, today_month].max, max_month].min.beginning_of_month
      @lodgings   = bookable_lodgings
      @availability_calendar = build_availability_calendar(@lodgings, month: @cal_month)
      render layout: false
    end

    private

    # Apporteur du séjour : la clé `ref` de l'URL, si elle figure dans
    # `Stay::REFERRALS`, va dans le draft de SESSION — c'est la session qui la
    # transporte d'une étape à l'autre et à travers les erreurs de validation,
    # sans champ caché qu'un formulaire pourrait oublier. Une valeur inconnue
    # est ignorée et n'efface pas un apporteur déjà retenu ; un lien d'un autre
    # apporteur, lui, le remplace (dernier lien suivi). Le draft est vidé à la
    # création du séjour : la demande suivante repart sans apporteur.
    def capture_referral
      key = Stay.referral_key(params[:ref])
      return if key.nil? || key == @draft.referral

      @draft.referral = key
      session[DRAFT_SESSION_KEY] = @draft.to_h
    end

    # Statistiques du site (2026-10-03) : chaque étape franchie compte dans
    # l'entonnoir, avec la même empreinte du jour que les pages vues du site —
    # c'est ce qui relie une demande à la source de la visite. Ne lève jamais :
    # la mesure ne doit pas gêner une réservation.
    def track_funnel(name)
      SiteStats::Tracker.new(request).record(kind: "event", name: name, path: request.path)
    rescue StandardError => error
      Rails.logger.warn("[site_stats] #{name} non enregistré : #{error.class}")
    end

    def load_draft
      @draft = Reservations::Draft.new(session[DRAFT_SESSION_KEY] || {})
    end

    # Fusionne des paramètres dans le draft courant sans toucher à la session.
    # Une valeur vide n'écrase JAMAIS une ancienne valeur : c'est ce qui permet à
    # chaque étape de ne soumettre que SES champs sans effacer le reste du draft.
    # `overwrite` lève la règle pour les collections que le formulaire courant
    # soumet vraiment — sans quoi vider un choix serait impossible : le retrait
    # d'une activité (participants remis à zéro) restait dans le devis et serait
    # parti en réservation.
    def merge_draft(attrs, overwrite: [])
      incoming = attrs.to_h.deep_symbolize_keys
      merged = @draft.to_h.merge(incoming) do |key, old, new|
        next new if overwrite.include?(key)

        new.nil? || (new.respond_to?(:empty?) && new.empty? && !old.nil?) ? old : new
      end
      Reservations::Draft.new(merged)
    end

    # Collections que le POST courant porte RÉELLEMENT (clé présente dans les
    # params bruts), par opposition à celles que `merged_draft_params` remplit
    # d'un tableau vide par défaut. Seules les premières ont le droit de vider
    # leur pendant dans le draft.
    #
    # Depuis le retrait de l'étape « activités », aucun formulaire du funnel ne
    # soumet plus `experiences`. On garde la règle parce que le paramètre reste
    # permis par rétrocompatibilité : un draft de session ouvert avant le
    # 2026-09-08 peut encore en porter, et doit rester effaçable.
    # Un champ de facturation VIDÉ doit rester vide : la fusion par défaut
    # garderait l'ancienne valeur, et un numéro de TVA refusé ne s'effacerait
    # jamais (c'est pourtant ce que le message d'erreur propose).
    BILLING_FIELDS = %i[invoice_requested billing_name billing_vat billing_no_vat billing_address
                        billing_zip billing_city billing_country].freeze

    def submitted_billing_fields
      raw = params[:reservation]
      return [] unless raw.respond_to?(:key?)

      BILLING_FIELDS.select { |key| raw.key?(key) }
    end

    def submitted_collections
      raw = params[:reservation]
      return [] unless raw.respond_to?(:key?)

      [:experiences].select { |key| raw.key?(key) }
    end

    # Lignes et total du devis, sous une forme que `deliver_later` sait
    # sérialiser (des chaînes et des entiers, pas de Struct).
    def email_quote(quote)
      { lines: quote.lines.map { |line| { label: line.label, amount_cents: line.amount_cents } },
        total_cents: quote.total_cents,
        deposit_cents: quote.deposit_cents }
    end

    def persist_draft(attrs, overwrite: [])
      @draft = merge_draft(attrs, overwrite: overwrite)
      session[DRAFT_SESSION_KEY] = @draft.to_h
      @draft
    end

    # Dates incohérentes : les deux sont saisies mais le départ ne suit pas
    # l'arrivée. Des dates absentes restent tolérées (l'étape 2 le signale).
    def invalid_stay_dates?(draft)
      return false if draft.arrival_date.blank? || draft.departure_date.blank?

      draft.departure_date <= draft.arrival_date
    end

    # Le mois demandé (« AAAA-MM »), ou nil quand il manque ou ne se lit pas.
    def month_param
      Date.strptime(params[:month].to_s, "%Y-%m")
    rescue Date::Error
      nil
    end

    def prepare_dates_view
      @lodgings              = bookable_lodgings
      @cal_month             = (@draft.arrival_date&.beginning_of_month || Date.current.beginning_of_month)
      @availability_calendar = build_availability_calendar(@lodgings, month: @cal_month)
    end

    def clear_draft
      session.delete(DRAFT_SESSION_KEY)
    end

    def merged_draft_params
      permitted = params.fetch(:reservation, {}).permit(
        :lodging_id, :arrival_date, :departure_date, :dogs_count,
        :adults, :children, :first_name, :last_name, :email, :phone, :group_name, :category,
        :spaces_note, :activities_note,
        # Facture (Michael 2026-10-03). Le verdict VIES n'est PAS permis : seul
        # Reservations::BillingCheck le pose.
        :invoice_requested, :billing_name, :billing_vat, :billing_no_vat, :billing_address,
        :billing_zip, :billing_city, :billing_country,
        # Draps (epic #260, phase 2) : deux compteurs, bloc « Options » de
        # l'étape Composition.
        :linen_single, :linen_double,
        needs: [],
        lodging_night_ids: [],
        per_night_resources: { tente: [], van: [], hamac_simple: [], hamac_double: [] },
        space_slots: { grande_salle: [], petite_salle: [], cuisine_pro: [] },
        meals: [:kind, :people], halls: [:kind, :date, :period],
        campings: [:kind, :people, :nights], vans: [:nights],
        pizza_parties: [:people], hamacs: [:kind, :count],
        experiences: [:id, :availability_id, :participants]
      ).to_h
      %i[meals halls campings vans pizza_parties hamacs experiences].each do |key|
        next unless permitted[key].is_a?(Hash)
        permitted[key] = permitted[key].values
      end
      %i[meals campings vans pizza_parties hamacs].each do |key|
        permitted[key] = Array(permitted[key]).reject { |row| row.values.all?(&:blank?) }
      end
      permitted[:halls] = Array(permitted[:halls]).reject { |row| row[:kind].blank? || row[:date].blank? || row[:period].blank? }
      permitted[:experiences] = Array(permitted[:experiences]).select { |r| r[:participants].to_i > 0 }
      # Catégorie : le funnel n'offre QUE les catégories publiques. Défense en
      # profondeur — un `category` forgé hors de cette liste (ex. `les4sources`,
      # réservé à l'usage interne) est neutralisé avant d'atteindre le Draft.
      permitted.delete(:category) unless Stay.public_categories.key?(permitted[:category])
      permitted
    end

    # Un choix gardé en session peut ne plus tenir : dates raccourcies, ou nuit
    # voisine prise entre-temps. La grille ne montre plus cette nuit comme
    # choisie, le devis ne doit donc plus la compter.
    def release_incomplete_weekend_nights
      ids = Array(@draft.lodging_night_ids)
      kept = ids.each_with_index.map do |id, index|
        id unless Reservations::WeekendNightRule.incomplete?(@stay_nights, index, @lodging_availability[id.to_i])
      end
      return if kept == ids

      @draft.lodging_night_ids = kept
      session[DRAFT_SESSION_KEY] = @draft.to_h
    end

    def build_stay_nights
      return [] if @draft.arrival_date.blank? || @draft.departure_date.blank?
      (@draft.arrival_date...@draft.departure_date).to_a
    end

    # Jours-colonnes de la grille ESPACES (epic #234, Phase 1) : départ INCLUS,
    # parce qu'une salle se loue à la journée. Même règle qu'en admin
    # (`StaysController#stay_days_for_spaces`) — ce qui est corrigé côté admin
    # l'est aussi côté client.
    def build_stay_days
      return [] if @draft.arrival_date.blank? || @draft.departure_date.blank?
      return [] if @draft.departure_date < @draft.arrival_date
      (@draft.arrival_date..@draft.departure_date).to_a
    end

    # Grille nuits × gîtes de l'étape 2. Statuts bloquants (Michael 2026-09-08) :
    # `Stay::BLOCKING_STATUSES` — une nuit tenue par une demande PRÉ-CONFIRMÉE
    # doit apparaître grisée, sans quoi le funnel vendrait une nuit que l'équipe
    # a déjà promise à quelqu'un d'autre.
    def build_stay_availability(lodgings, nights)
      return {} if nights.empty?
      start_date = nights.first
      end_date   = nights.last
      lodgings.each_with_object({}) do |lodging, result|
        room_ids = lodging.rooms.pluck(:id)
        reserved = Reservation.includes(:booking)
          .where(date: start_date..end_date, room: room_ids, booking: { status: Stay::BLOCKING_STATUSES })
          .pluck(:date).to_set
        unavail  = lodging.unavailabilities.where(date: start_date..end_date).pluck(:date).to_set
        occupied = reserved | unavail
        result[lodging.id] = nights.map { |night| !occupied.include?(night) }
      end
    end

    def bookable_lodgings
      names = ["La Hulotte", "La Chevêche", "Le Grand-Duc"]
      Lodging.where(name: names).sort_by { |l| names.index(l.name) || 99 }
    end

    # Construit les données pour le Gantt calendrier des disponibilités (1 mois).
    # Statuts bloquants (Michael 2026-09-08) : `Stay::BLOCKING_STATUSES` — ce
    # calendrier annonce au public ce qui est libre, il doit dire la même chose
    # que le veto de `Lodging#available_between?`.
    def build_availability_calendar(lodgings, month: nil)
      month   = (month || Date.current).beginning_of_month
      start   = month
      finish  = month.end_of_month
      dates   = (start..finish).to_a

      lodging_rows = lodgings.map do |lodging|
        reserved = Reservation.includes(:booking)
          .where(date: start..finish, room: lodging.rooms.pluck(:id), booking: { status: Stay::BLOCKING_STATUSES })
          .pluck(:date).to_set
        unavail = lodging.unavailabilities.where(date: start..finish).pluck(:date).to_set
        { name: lodging.name, occupied: reserved | unavail }
      end

      hall_rows = HALL_KIND_TO_SPACE.filter_map do |_kind, space_name|
        space = Space.find_by(name: space_name)
        next unless space
        booked = SpaceReservation.includes(:space_booking)
          .where(date: start..finish, space: space, space_booking: { status: Stay::BLOCKING_STATUSES })
          .pluck(:date).to_set
        { name: space_name, occupied: booked }
      end

      { dates: dates, lodging_rows: lodging_rows, hall_rows: hall_rows }
    end
  end
end
