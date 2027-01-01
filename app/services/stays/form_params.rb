module Stays
  # Ce que le formulaire admin d'un séjour envoie (`params[:stay]`), lu une fois
  # pour la création, la modification et le devis : la composition (`draft`) et
  # les choix de l'équipe (statut, canal, prix imposé, paiement initial).
  # Rien n'est enregistré ici.
  class FormParams
    def initialize(params, user:)
      @params = params
      @user = user
    end

    # Construit un `Reservations::Draft` (contrat commun Builder/PricingModel)
    # depuis les paramètres du formulaire admin.
    def draft
      contact = customer_contact
      Reservations::Draft.new(
        # Le <select> gîte (mode chambres) OU, à défaut, le 1er gîte sélectionné dans
        # la grille nuit par nuit (mode gîte entier). Le Builder/AdminUpdater posent
        # UN Booking par gîte : comme le funnel, un séjour multi-gîtes se ramène au
        # 1er gîte choisi (limitation assumée du modèle mono-Booking, issue #138).
        lodging_id:     params[:lodging_id].presence || Array(params[:lodging_night_ids]).map { |v| v.to_s.presence }.compact.first,
        booking_type:   params[:booking_type],
        room_ids:       room_ids,
        # Grille hébergement nuit par nuit (parité funnel) : le gîte occupé nuit par
        # nuit. Le Draft dérive `lodging` de la 1re nuit ; DraftReconstructor le
        # reconstruit depuis les Booking. Absent (mode chambres / select) → nil.
        lodging_night_ids: params[:lodging_night_ids],
        arrival_date:   params[:arrival_date],
        departure_date: params[:departure_date],
        arrival_time:   params[:arrival_time],
        departure_time: params[:departure_time],
        adults:         params[:adults],
        children:       params[:children],
        dogs_count:     params[:dogs_count],
        group_name:     params[:group_name],
        # Catégorie de séjour (Michael 2026-07-21) : le `<select>` du form admin
        # circule par le Draft, comme `group_name`, jusqu'au Stay (Builder/Updater).
        category:       params[:category],
        customer_id:    contact[:customer_id],
        first_name:     contact[:first_name],
        last_name:      contact[:last_name],
        email:          contact[:email],
        phone:          contact[:phone],
        customer_type:     contact[:customer_type],
        organization_name: contact[:organization_name],
        experiences:    activity_entries,
        halls:          space_entries,
        # Dehors, nuit par nuit : le Draft en dérive `campings`/`vans`/`hamacs`,
        # par le même chemin que la réservation en ligne.
        per_night_resources: params[:per_night_resources],
        meals:          meal_entries,
        # Draps (epic #260, phase 2) : deux compteurs du bloc « Options », parité
        # funnel — mêmes clés, même devis, même persistance.
        linen_single:   params[:linen_single],
        linen_double:   params[:linen_double],
        linen_included: params[:linen_included],
        extra_lodging_id: params[:extra_lodging_id],
        # Terrasse (ADMIN uniquement, décision Michael 2026-07-20) : lignes datées
        # {date, people}. Le funnel public ne porte JAMAIS cette clé (non permise
        # dans le contrôleur public) ; ce contrôleur admin la lit du form.
        terrasses:      terrace_entries,
        # Espaces date-par-date (issue parité funnel) : grille nuits × espaces,
        # MÊME représentation que le funnel public (`space_slots[kind][night_idx]`).
        # Le concern SpaceComposition la fusionne avec `halls` (mutuellement
        # exclusifs ici : le form rend la grille OU les lignes, jamais les deux).
        space_slots:    params[:space_slots],
        # Précision libre du besoin d'espace (textarea de la grille espaces, parité
        # funnel) : rangée à la création dans la note interne préfixée du
        # SpaceBooking (SpaceComposition), visible dans la modale admin.
        spaces_note:    params[:spaces_note]
      )
    end

    def status
      params[:status]
    end

    # Canal d'attribution du séjour (epic #81, Phase 3). Validé contre `SOURCES`
    # (le service borne / préserve ensuite). nil si absent ou forgé — l'appelant
    # décide du repli (create → "manual" ; update → source d'origine préservée).
    def source
      src = params[:source]
      Stay::SOURCES.include?(src) ? src : nil
    end

    # Attribution OTA à propager au Booking d'occupation (Airbnb/Booking.com/web).
    def platform
      params[:platform].presence
    end

    # Prix imposé (€ saisis) → cents. Vide = nil (pas d'override → devis B2C).
    # Tolère la virgule décimale (locale FR) et un éventuel symbole/espaces.
    def price_override_cents
      raw = params[:price_override].to_s.strip
      return nil if raw.blank?
      normalized = raw.tr(",", ".").delete("^0-9.-")
      return nil if normalized.blank?
      cents = (BigDecimal(normalized) * 100).round
      # Négatif = saisie invalide, jamais un prix (le `min: 0` du champ n'est
      # qu'un garde-fou client). 0 € reste un override valide.
      cents.negative? ? nil : cents
    rescue ArgumentError
      nil
    end

    def force_availability?
      ActiveModel::Type::Boolean.new.cast(params[:force_availability])
    end

    # Paiement initial en attente (création, refonte 2026-07-22) : case cochée.
    def create_initial_payment?
      ActiveModel::Type::Boolean.new.cast(params[:create_initial_payment])
    end

    # Montant (€ saisis) du paiement initial → cents. Vide/invalide = nil (le Builder
    # retombe alors sur l'acompte du devis). Même normalisation FR que le prix imposé.
    def initial_payment_amount_cents
      raw = params[:initial_payment_amount].to_s.strip
      return nil if raw.blank?
      normalized = raw.tr(",", ".").delete("^0-9.-")
      return nil if normalized.blank?
      cents = (BigDecimal(normalized) * 100).round
      cents.positive? ? cents : nil
    rescue ArgumentError
      nil
    end

    private

    attr_reader :params

    # Chambres cochées (mode chambres seules, epic #81, Phase 5). Tableau de la
    # forme stay[room_ids][] ; on ne garde que des entiers exploitables.
    def room_ids
      Array(params[:room_ids]).map { |id| id.to_i }.reject(&:zero?)
    end

    # Lignes de cuisine {id, kind, date, moment, people, notes} — on écarte les
    # lignes incomplètes. L'`id` (champ caché du form) permet la réconciliation en
    # place : sans lui, éditer un séjour effacerait la validation de la cuisine.
    def meal_entries
      rows = rows_of(:meals)
      rows.filter_map do |row|
        kind   = row[:kind].to_s
        people = row[:people].to_i
        next if kind.blank? || people < 1
        { id:     row[:id].presence,
          kind:   kind,
          date:   row[:date].to_s.presence,
          moment: row[:moment].to_s.presence,
          people: people,
          notes:  row[:notes].to_s.presence }
      end
    end

    # Terrasse datée {date, people} — une ligne par JOUR d'occupation. On écarte les
    # lignes incomplètes (sans date ou sans personnes). ADMIN uniquement.
    def terrace_entries
      rows = rows_of(:terrasses)
      rows.filter_map do |row|
        date   = row[:date].to_s.presence
        people = row[:people].to_i
        next if date.blank? || people < 1
        { date: date, people: people }
      end
    end

    # Coordonnées client : soit un client existant sélectionné — on transmet alors
    # son `customer_id`, seule identité fiable depuis qu'un client peut vivre sans
    # email (issue #232) — soit un nouveau client saisi à la volée, sans
    # `customer_id` pour que Builder/Updater créent bien une fiche neuve.
    def customer_contact
      if params[:customer_mode].to_s == "new"
        nc = params[:new_customer] || {}
        { first_name: nc[:first_name], last_name: nc[:last_name], email: nc[:email], phone: nc[:phone],
          customer_type: nc[:customer_type], organization_name: nc[:organization_name] }
      elsif (customer = Customer.find_by(id: params[:customer_id]))
        { customer_id: customer.id,
          first_name: customer.first_name, last_name: customer.last_name, email: customer.email, phone: customer.phone,
          customer_type: customer.customer_type, organization_name: customer.organization_name }
      else
        {}
      end
    end

    # Entrées d'activités : une ligne déjà enregistrée porte son créneau
    # (`availability_id`), une nouvelle l'activité, le jour et l'heure convenus
    # (Michael, 2026-12-30). On borne au périmètre de l'utilisateur. Un jour ou une
    # heure qui manque n'écarte pas la ligne : l'enregistrement le dit.
    def activity_entries
      rows = rows_of(:experiences)
      slots = ExperienceAvailability.for_user(@user).where(id: rows.pluck(:availability_id)).index_by(&:id)
      experiences = Experience.for_user(@user).where(id: rows.pluck(:experience_id)).ids

      rows.filter_map do |row|
        participants = row[:participants].to_i
        next if participants < 1

        entry = { participants: participants, status: row[:status].presence_in(ExperienceBooking::ADMIN_CREATABLE_STATUSES) }
        if row[:availability_id].present?
          slot = slots[row[:availability_id].to_i]
          entry.merge(id: slot.experience_id, availability_id: slot.id) if slot
        elsif experiences.include?(row[:experience_id].to_i)
          entry.merge(id: row[:experience_id].to_i, date: row[:date].to_s, starts_at: row[:starts_at].to_s)
        end
      end
    end

    # Entrées d'espaces (epic #66, Phase 2) : chaque ligne du form porte un espace
    # (`kind` = clé de pricing grande_salle/petite_salle/cuisine_pro), une `date` et
    # une `period` (journee/soiree/journee_et_soiree). On écarte les lignes
    # incomplètes ; le résultat alimente `Reservations::Draft#halls` — commun au
    # devis (PricingModel) ET à la persistance (SpaceComposition).
    def space_entries
      rows = rows_of(:halls)
      rows.filter_map do |row|
        kind   = row[:kind].to_s
        date   = row[:date].to_s
        period = row[:period].to_s
        next if kind.blank? || date.blank? || period.blank?
        { kind: kind, date: date, period: period }
      end
    end

    # Des lignes envoyées en objet numéroté ou en liste.
    def rows_of(key)
      rows = params[key]
      rows.respond_to?(:values) ? rows.values : Array(rows)
    end
  end
end
