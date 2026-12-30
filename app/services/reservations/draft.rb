module Reservations
  # Panier de séjour en cours de composition (B2C /reservation). PORO sérialisé
  # en session — aucune écriture DB tant que le client n'a pas soumis. Implémente
  # le contrat de stay_draft attendu par PricingModel (#lodging, #nights,
  # #dogs_count, #campings, #vans, #halls, #meals, #pizza_parties).
  #
  # FR-only (Q7), pas de politique d'annulation embarquée (Q8) : le draft ne
  # transporte que la composition tarifable.
  class Draft
    attr_accessor :lodging_id, :lodging_night_ids, :per_night_resources,
                  # Hébergement d'appoint, en plus du gîte et pour tout le séjour
                  # (Michael 2026-12-22) : la tiny house d'un·e facilitateur·rice.
                  :extra_lodging_id,
                  :arrival_date, :departure_date,
                  :arrival_time, :departure_time,
                  :dogs_count,
                  :halls, :space_slots, :meals, :pizza_parties,
                  # Draps (epic #260, phase 2, décision 6) : option du séjour,
                  # facturée par LIT et non par nuit. Deux compteurs, portés par
                  # le funnel public ET le formulaire admin.
                  :linen_single, :linen_double,
                  # Draps compris dans le prix (mises au vert, Michael
                  # 2026-12-22) : comptés et préparés, facturés 0 €.
                  :linen_included,
                  # Terrasse (ADMIN uniquement, décision Michael 2026-07-20) :
                  # lignes datées `[{date:, people:}]` — une par JOUR d'occupation,
                  # comme les repas datés. Le funnel public ne la porte JAMAIS
                  # (non permis dans le contrôleur public).
                  :terrasses,
                  :experiences,
                  :first_name, :last_name, :email, :phone, :group_name,
                  # Identité du client EXISTANT choisi en admin (issue #232).
                  # Depuis qu'un client peut vivre sans email, l'email n'est plus
                  # une clé : `Customer.where(email: nil).first_or_initialize`
                  # rattacherait tous ces séjours à la même personne. Quand ce
                  # champ est présent, Builder et AdminUpdater résolvent le client
                  # par son id et ne cherchent JAMAIS par email.
                  :customer_id,
                  # Client organisation vs particulier (form admin, addendum) :
                  # `customer_type` ("individual"/"organization") + le nom du
                  # groupe/organisation. Portés à la CRÉATION d'un nouveau client.
                  :customer_type, :organization_name,
                  :adults, :children,
                  # Catégorie de séjour (Michael 2026-07-21) — clé stable
                  # `Stay::CATEGORIES`. Portée par le funnel public (étape
                  # coordonnées) ET le form admin ; posée telle quelle sur le Stay
                  # à la création/édition. Optionnelle (nil autorisé).
                  :category,
                  # Chambres seules (epic #81, Phase 5) : mode d'occupation de
                  # l'hébergement — "lodging" (gîte entier, défaut) ou "rooms"
                  # (sous-ensemble de chambres du gîte). `room_ids` porte les
                  # chambres cochées ; il n'a de sens qu'en mode "rooms".
                  :booking_type,
                  # Précision libre du besoin d'ESPACE (funnel public, textarea
                  # sous la grille des espaces) : rangée à la CRÉATION dans la note
                  # INTERNE du SpaceBooking (préfixe « Demande client espaces : »)
                  # pour que l'équipe la voie dans la modale admin. Optionnelle.
                  :spaces_note,
                  # Activités qui intéressent le groupe (bloc « Activités » de
                  # l'étape Composition, texte libre — Michael 2026-10-03). Le
                  # module Activités de Claudy n'est pas encore ouvert au public :
                  # la demande est rangée dans la note INTERNE du séjour, que
                  # l'équipe lit aussi dans l'email de nouvelle demande.
                  :activities_note,
                  # Ce que dit une demande de mise au vert et qui n'a pas de champ
                  # (`Retreats::SubmitRequest`, Michael 2026-12-22) : recopié dans
                  # la note interne. Jamais lu depuis les params d'un formulaire.
                  :request_note,
                  # Facture demandée (étape Coordonnées — Michael 2026-10-03) :
                  # la case « Besoin d'une facture ? » et les coordonnées de
                  # facturation, vérifiées par Reservations::BillingCheck. À la
                  # création, le séjour passe en « facture à fournir » et ces
                  # coordonnées vont dans sa note interne.
                  :invoice_requested, :billing_name, :billing_vat, :billing_no_vat,
                  :billing_address, :billing_zip, :billing_city, :billing_country,
                  # Verdict VIES posé par BillingCheck (« valid »,
                  # « unavailable », « not_applicable ») et la raison sociale
                  # connue de VIES. Jamais lus depuis les params du formulaire.
                  :billing_vies_status, :billing_vies_name,
                  # Besoins pré-sélectionnés à l'étape 1 du funnel (cards
                  # cochables : gite, camping, van, salles, repas, activites).
                  # Purement UI — pilote le masquage/affichage des blocs à
                  # l'étape 2 et survit aux allers-retours via la session. Jamais
                  # persisté en base. Tableau de clés (String).
                  :needs,
                  # Apporteur du séjour (Michael, 2026-10-18) : clé de
                  # `Stay::REFERRALS` lue dans le `?ref=` de l'URL d'entrée du
                  # funnel. Jamais soumise par un formulaire : le contrôleur
                  # public la pose en session, le Builder la recopie sur le Stay.
                  :referral

    # Backing stores pour campings/vans/hamacs (utilisés quand per_night_resources absent)
    attr_writer :campings, :vans, :hamacs
    attr_writer :room_ids

    def initialize(attrs = {})
      attrs = (attrs || {}).symbolize_keys
      @lodging_id        = attrs[:lodging_id].presence
      @extra_lodging_id  = attrs[:extra_lodging_id].presence
      @lodging_night_ids = Array(attrs[:lodging_night_ids]).map { |id| id.presence }
      @per_night_resources = parse_per_night_resources(attrs[:per_night_resources])
      @arrival_date      = parse_date(attrs[:arrival_date])
      @departure_date    = parse_date(attrs[:departure_date])
      @arrival_time      = attrs[:arrival_time].presence
      @departure_time    = attrs[:departure_time].presence
      @dogs_count        = attrs[:dogs_count].to_i
      @adults            = attrs[:adults].to_i
      @children          = attrs[:children].to_i
      @campings          = symbolize_rows(attrs[:campings])
      @vans              = symbolize_rows(attrs[:vans])
      @halls             = symbolize_rows(attrs[:halls])
      @space_slots       = parse_space_slots(attrs[:space_slots])
      @meals             = symbolize_rows(attrs[:meals])
      @terrasses         = symbolize_rows(attrs[:terrasses])
      @pizza_parties     = symbolize_rows(attrs[:pizza_parties])
      @linen_single      = attrs[:linen_single].to_i
      @linen_double      = attrs[:linen_double].to_i
      @linen_included    = ActiveModel::Type::Boolean.new.cast(attrs[:linen_included]) || false
      @hamacs            = symbolize_rows(attrs[:hamacs])
      @experiences       = symbolize_rows(attrs[:experiences])
      @booking_type      = attrs[:booking_type].presence
      @room_ids          = normalize_room_ids(attrs[:room_ids])
      @first_name        = attrs[:first_name].presence
      @last_name         = attrs[:last_name].presence
      @email             = attrs[:email].presence
      @phone             = attrs[:phone].presence
      @customer_id       = attrs[:customer_id].presence
      @category          = attrs[:category].presence
      @customer_type     = attrs[:customer_type].presence || "individual"
      @organization_name = attrs[:organization_name].presence
      # Un séjour d'ORGANISATION est un séjour de groupe : sans nom de groupe
      # saisi, c'est l'organisation qui nomme le séjour. Sans ce repli, les
      # réservables d'une organisation (qui n'a ni prénom ni nom) s'affichaient
      # anonymes dans le calendrier et les listes.
      @group_name        = attrs[:group_name].presence || @organization_name
      @spaces_note       = attrs[:spaces_note].presence
      @activities_note   = attrs[:activities_note].presence
      @request_note      = attrs[:request_note].presence
      @invoice_requested = ActiveModel::Type::Boolean.new.cast(attrs[:invoice_requested]) || false
      @billing_name      = attrs[:billing_name].presence
      @billing_vat       = attrs[:billing_vat].presence
      # « Sans numéro de TVA » (une école, une ASBL non assujettie) : seule
      # façon de passer outre le numéro, obligatoire sinon (Michael 2026-10-03).
      @billing_no_vat    = ActiveModel::Type::Boolean.new.cast(attrs[:billing_no_vat]) || false
      @billing_address   = attrs[:billing_address].presence
      @billing_zip       = attrs[:billing_zip].presence
      @billing_city      = attrs[:billing_city].presence
      @billing_country   = attrs[:billing_country].presence || "BE"
      @billing_vies_status = attrs[:billing_vies_status].presence
      @billing_vies_name   = attrs[:billing_vies_name].presence
      @needs             = normalize_needs(attrs[:needs])
      @referral          = Stay.referral_key(attrs[:referral])
    end

    # --- Contrat PricingModel ---------------------------------------------

    # Un appoint demandé sans gîte EST l'hébergement du séjour : on ne le perd
    # pas, et tout ce qui lit `lodging` (dispo, nuits, devis) le voit.
    def lodging
      id = lodging_night_ids.compact.first.presence || lodging_id || extra_lodging_candidate&.id
      @lodging ||= id.present? ? Lodging.find_by(id: id) : nil
    end

    # L'hébergement d'appoint, ou nil. Jamais un des trois gîtes du site : ils
    # se choisissent dans la grille, et leur barème n'est pas à la nuit.
    def extra_lodging
      candidate = extra_lodging_candidate
      candidate if candidate && candidate.id != lodging&.id
    end

    def nights
      return 0 if arrival_date.blank? || departure_date.blank?
      (departure_date - arrival_date).to_i.clamp(0, 10_000)
    end

    # --- Chambres seules (epic #81, Phase 5) ------------------------------

    # Ids des chambres cochées (Integer, dédupliqués). Vide hors mode "rooms".
    def room_ids
      Array(@room_ids)
    end

    # L'occupation vise-t-elle un SOUS-ENSEMBLE de chambres (et non le gîte
    # entier) ? Piloté par le seul `booking_type` — l'UI le fixe explicitement.
    # `room_ids` peut être vide (rien de coché) : c'est alors une saisie
    # incomplète, tranchée par la validation du Builder/Updater, pas ici.
    def rooms_mode?
      booking_type.to_s == "rooms"
    end

    # NOUVEAU client « organisation » sans nom d'organisation (Michael
    # 2026-12-14) : la fiche ne passerait pas la validation de `Customer`
    # (`organization_name` exigé), et le `save!` tombait en erreur générique.
    # Builder et AdminUpdater refusent donc le brouillon AVANT d'écrire quoi que
    # ce soit, avec un message qui dit quoi compléter. Un client existant
    # (`customer_id`) n'est jamais concerné : sa fiche ne change pas ici.
    def organization_name_missing?
      customer_id.blank? && customer_type.to_s == "organization" && organization_name.blank?
    end

    ORGANIZATION_NAME_MISSING = "Indique le nom du groupe / de l'organisation du nouveau client " \
                                "(ou repasse le client en « Particulier »).".freeze

    # Une grille par nuit ne peut JAMAIS déborder la fenêtre du séjour : on la
    # borne à `nights`, même garde qu'à la persistance (`night_value_ranges`,
    # revue Forge F1). Deux cas réels sans ce garde-fou : une grille forgée plus
    # longue que le séjour, et le raccourcissement des dates dans le form admin
    # (le devis live partait avec la grille de l'ancienne fenêtre et facturait
    # des nuits au-delà du départ). Sans dates exploitables — duplication, où
    # `Stays::DuplicateService` les vide — on laisse la grille intacte.
    def night_values(values)
      values = Array(values)
      window = nights
      window.positive? ? values.first(window) : values
    end

    # Quand per_night_resources présent, on calcule depuis les comptes per-nuit.
    # Sinon, on retourne le backing store @campings (backward compat).
    def campings
      pnr = per_night_resources
      return @campings if pnr.blank?

      night_values(pnr["tente"]).filter_map do |people|
        next if people.to_i < 1
        { kind: "tente", people: people.to_i, nights: 1 }
      end
    end

    def vans
      pnr = per_night_resources
      return @vans if pnr.blank?

      night_values(pnr["van"]).filter_map do |count|
        next if count.to_i < 1
        { nights: 1 }
      end
    end

    def hamacs
      pnr = per_night_resources
      return @hamacs if pnr.blank?

      result = []
      %w[simple double].each do |kind|
        night_values(pnr["hamac_#{kind}"]).each do |count|
          next if count.to_i < 1
          result << { kind: kind, count: count.to_i, nights: 1 }
        end
      end
      result
    end

    # Contrat PricingModel pour les draps : [{kind:, count:}], types à zéro exclus.
    # Un seul chemin de lecture pour le devis, la persistance et l'édition.
    def linens
      { "single_bed" => linen_single.to_i, "double_bed" => linen_double.to_i }
        .filter_map { |kind, count| { kind: kind, count: count } if count.positive? }
    end

    def linens?
      linens.any?
    end

    # --- Sérialisation session --------------------------------------------

    def to_h
      {
        lodging_id:         lodging_id,
        lodging_night_ids:  lodging_night_ids,
        extra_lodging_id:   extra_lodging_id,
        per_night_resources: per_night_resources,
        arrival_date:       arrival_date&.iso8601,
        departure_date:     departure_date&.iso8601,
        arrival_time:       arrival_time,
        departure_time:     departure_time,
        dogs_count:         dogs_count,
        adults:             adults,
        children:           children,
        campings:           campings,
        vans:               vans,
        halls:              halls,
        space_slots:        space_slots,
        meals:              meals,
        terrasses:          terrasses,
        pizza_parties:      pizza_parties,
        hamacs:             hamacs,
        linen_single:       linen_single,
        linen_double:       linen_double,
        linen_included:     linen_included,
        experiences:        experiences,
        booking_type:       booking_type,
        room_ids:           room_ids,
        first_name:         first_name,
        last_name:          last_name,
        email:              email,
        phone:              phone,
        group_name:         group_name,
        category:           category,
        customer_type:      customer_type,
        organization_name:  organization_name,
        spaces_note:        spaces_note,
        activities_note:    activities_note,
        request_note:       request_note,
        invoice_requested:  invoice_requested,
        billing_name:       billing_name,
        billing_vat:        billing_vat,
        billing_no_vat:     billing_no_vat,
        billing_address:    billing_address,
        billing_zip:        billing_zip,
        billing_city:       billing_city,
        billing_country:    billing_country,
        billing_vies_status: billing_vies_status,
        billing_vies_name:  billing_vies_name,
        needs:              needs,
        referral:           referral
      }
    end

    def quote(deposit_rate: Pricing::Catalog.default_deposit_rate)
      PricingModel.quote(self, deposit_rate: deposit_rate)
    end

    # Le draft porte-t-il au moins une activité exploitable (créneau, ou jour posé
    # par l'équipe, + participants) ?
    # Sert au gate « contenu réservable » élargi (séjour activités-seules, issue #80).
    def bookable_experiences?
      Array(experiences).any? do |entry|
        entry = entry.symbolize_keys if entry.respond_to?(:symbolize_keys)
        (entry[:availability_id].present? || entry[:date].present?) && entry[:participants].to_i >= 1
      end
    end

    private

    def extra_lodging_candidate
      return @extra_lodging_candidate if defined?(@extra_lodging_candidate)

      found = extra_lodging_id.present? ? Lodging.find_by(id: extra_lodging_id) : nil
      @extra_lodging_candidate = found && !Pricing::Catalog.site_lodging?(found.name) ? found : nil
    end

    def parse_date(value)
      return value if value.is_a?(Date)
      Date.parse(value.to_s)
    rescue ArgumentError, TypeError
      nil
    end

    def symbolize_rows(rows)
      Array(rows).map { |row| row.respond_to?(:symbolize_keys) ? row.symbolize_keys : row }
    end

    # Besoins → clés String dédupliquées, ordre stable, sans blanc. Bornées aux
    # clés connues du funnel (défense en profondeur — un besoin forgé est ignoré).
    KNOWN_NEEDS = %w[gite salles camping van repas activites].freeze
    def normalize_needs(values)
      Array(values).map { |v| v.to_s.strip }.reject(&:empty?).uniq & KNOWN_NEEDS
    end

    # Chambres cochées → Integer dédupliqués, ordre stable, sans zéro/blanc.
    def normalize_room_ids(ids)
      Array(ids).map { |id| id.to_i }.reject(&:zero?).uniq
    end

    def parse_per_night_resources(pnr)
      return {} if pnr.blank?
      pnr = pnr.respond_to?(:to_unsafe_h) ? pnr.to_unsafe_h : pnr.to_h
      pnr.transform_keys(&:to_s).transform_values { |arr| Array(arr).map { |v| v.to_s } }
    end

    def parse_space_slots(slots)
      return {} if slots.blank?
      h = slots.respond_to?(:to_unsafe_h) ? slots.to_unsafe_h : slots.to_h
      h.transform_keys(&:to_s).transform_values { |arr| Array(arr).map(&:to_s) }
    end
  end
end
