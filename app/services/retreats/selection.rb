module Retreats
  # Les choix d'un groupe, tels que la page les envoie, bornés et vérifiés.
  #
  # Tout ce qui sort des contraintes du formulaire est ramené dedans (pas plus
  # de 15 personnes) ou refusé (`errors`). Les jours se
  # désignent par leur rang dans le séjour (0 = l'arrivée), pour que les choix
  # tiennent quand la date change ou n'est pas encore connue.
  class Selection
    def initialize(params, availability: Availability.new)
      @params = params.to_h.deep_stringify_keys
      @availability = availability
    end

    attr_reader :availability

    def formula = @formula ||= Catalog.formula(@params["formula"]) || Catalog.formula("r24")
    def overnight? = formula.nights.positive?
    def flexible? = @params["mode"] == "flexible"

    def people = @params["people"].to_i.clamp(formula.min, formula.max)
    def sleepers = overnight? ? @params["sleepers"].to_i.clamp(1, people) : 0
    def margin = flexible? ? 0 : @params["margin"].to_i.clamp(0, Catalog::MAX_MARGIN)

    def lodging
      return unless overnight?

      @lodging ||= Catalog.lodgings.find { |l| l.id == @params["lodging_id"].to_i }
    end

    def facilitator? = overnight? && truthy?(@params["facilitator"])
    def tiny_house = facilitator? && truthy?(@params["tiny"]) ? (@tiny_house ||= Catalog.tiny_house) : nil

    def hall = Catalog::HALLS.key?(@params["hall"]) ? @params["hall"] : Catalog::HALLS.keys.first

    # La salle est louée d'office du début à la fin du séjour (Michael,
    # 2026-12-22) : rang du jour → ["jour", "soir"], sans soirée le dernier jour.
    # Le jour d'arrivée compte en entier, même si le groupe arrive à 16h.
    def slots
      (0..formula.nights).to_h { |day| [day, day == formula.nights ? %w[jour] : %w[jour soir]] }
    end

    # L'arrivée choisie ; en « Je suis flexible », le premier créneau libre des
    # mois demandés, posé à titre provisoire pour que la demande ait une date.
    def arrival
      return @arrival if defined?(@arrival)

      @arrival = flexible? ? months_days.find { |day| free?(day) } : parse_date(@params["arrival"])
    end

    # Pour le prix seulement : une date plausible quand aucune n'est retenue.
    def pricing_arrival = arrival || months_days.first || candidate_days(availability.from..availability.to).first

    def departure = arrival && arrival + formula.nights

    def months
      Array(@params["months"]).filter_map { |month| parse_date("#{month}-01") }.uniq.sort.first(12)
    end

    def moment = Catalog::MOMENTS.key?(@params["moment"]) ? @params["moment"] : "egal"

    # Les activités souhaitées : [{ key:, experience:, people:, day: }].
    def wishes
      @wishes ||= [donkeys_wish, simple_wish(:tour, people), simple_wish(:disc, disc_people)].compact
    end

    def disc? = wishes.any? { |wish| wish[:key] == :disc }

    def meals = PublicFoodOffer.visible? ? Catalog::MEALS.keys & Array(@params["meals"]).map(&:to_s) : []

    def referral = Stay.referral_key(@params["referral"])

    def text(key) = @params[key].to_s.strip.presence

    def organization_type = (Catalog::ORGANIZATION_TYPES & [@params["organization_type"]]).first
    def invoice? = truthy?(@params["invoice_requested"])

    # Ce qui empêche d'envoyer la demande, par champ. Vide = tout va bien.
    def errors
      @errors ||= {}.tap do |errors|
        date_error&.then { |message| errors[:dates] = message }
        errors[:lodging_id] = lodging_error if lodging_error
        if arrival && tiny_house && !availability.lodging_free?(tiny_house, arrival, formula.nights)
          errors[:tiny] = "La tiny house n'est plus libre à vos dates."
        end
        if arrival && !availability.hall_free?(hall, hall_dates)
          errors[:hall] = "Cette salle n'est plus libre à vos dates."
        end
        errors[:organization] = "Indiquez le nom de votre organisation." if text("organization").nil?
        errors[:first_name] = "Indiquez votre prénom." if text("first_name").nil?
        errors[:email] = "Indiquez une adresse e-mail valide." unless Customer.exploitable_email?(text("email"))
        errors[:phone] = phone_error if phone_error
      end
    end

    # Le panier que lisent le devis et l'enregistrement, comme /reservation.
    def draft(arrival: self.arrival)
      Reservations::Draft.new(
        arrival_date: arrival, departure_date: arrival && arrival + formula.nights,
        arrival_time: formula.starts, departure_time: formula.ends,
        lodging_id: lodging&.id, extra_lodging_id: tiny_house&.id,
        adults: people, children: 0, dogs_count: 0,
        space_slots: Catalog.hall_spaces(hall).index_with { (0..formula.nights).map { |day| period(slots[day]) } },
        linen_single: sleepers, linen_included: true,
        category: "retreat", referral: referral,
        customer_type: "organization", organization_name: text("organization"), group_name: text("organization"),
        first_name: text("first_name"), last_name: text("last_name"), email: text("email"), phone: text("phone"),
        invoice_requested: invoice?, billing_name: text("billing_name"), billing_vat: text("billing_vat"),
        billing_no_vat: truthy?(@params["billing_no_vat"]), billing_address: text("billing_address"),
        billing_zip: text("billing_zip"), billing_city: text("billing_city"), billing_country: text("billing_country")
      )
    end

    # Ce que la page de remerciement relit : les choix, sans coordonnées ni texte libre.
    def summary
      @params.slice("formula", "mode", "margin", "months", "moment", "people", "sleepers", "lodging_id", "facilitator",
                    "tiny", "hall", "donkeys", "donkeys_day", "tour", "disc", "disc_people")
             .merge("arrival" => flexible? ? nil : arrival&.iso8601)
    end

    private

    def truthy?(value) = ActiveModel::Type::Boolean.new.cast(value) || false

    def parse_date(value)
      Date.iso8601(value.to_s)
    rescue Date::Error
      nil
    end

    def period(parts) = parts.include?("soir") ? "journee_et_soiree" : "journee"

    def hall_dates(day = arrival) = (day..day + formula.nights).to_a

    def disc_people = @params["disc_people"].to_i.clamp(1, Catalog::EXPERIENCE_MAX[:disc])

    # D'office tout le groupe (Michael, 2026-12-22), le matin seulement, de 10h à 12h : jamais le jour d'arrivée quand on
    # arrive à 16h.
    def donkeys_wish
      wish = simple_wish(:donkeys, people)
      wish&.merge(day: overnight? ? @params["donkeys_day"].to_i.clamp(1, formula.nights) : 0,
                  starts_at: Catalog::DONKEYS_START)
    end

    def simple_wish(key, count)
      return unless truthy?(@params[key.to_s])

      experience = Catalog.experience(key)
      experience && { key: key, experience: experience, people: count }
    end

    # Les nuits du week-end se libèrent trop tard pour les ménages : avec nuit,
    # du lundi au jeudi, départ compris (Michael, 2026-12-22).
    def allowed?(day)
      return false unless day.between?(availability.from, availability.to)
      return day.wday >= 1 && day.wday + formula.nights <= 4 if overnight?
      return true unless flexible?

      { "semaine" => day.on_weekday?, "weekend" => day.on_weekend? }.fetch(moment, true)
    end

    def candidate_days(days) = days.lazy.select { |day| allowed?(day) }

    def months_days = @months_days ||= months.flat_map { |month| candidate_days(month..month.end_of_month).to_a }

    def free?(day)
      (lodging.nil? || availability.lodging_free?(lodging, day, formula.nights)) &&
        (tiny_house.nil? || availability.lodging_free?(tiny_house, day, formula.nights)) &&
        availability.hall_free?(hall, hall_dates(day))
    end

    def date_error
      if flexible?
        return "Choisissez au moins un mois." if months.empty?
        return "Rien n'est libre ces mois-là. Choisissez un autre mois." if arrival.nil?
      elsif arrival.nil?
        "Choisissez votre jour d'arrivée."
      elsif !allowed?(arrival)
        overnight? ? "Les séjours avec nuit ont lieu entre le lundi et le jeudi." : "Choisissez une date à venir."
      end
    end

    def lodging_error
      return unless overnight?
      return "Choisissez un gîte." if lodging.nil?
      return "#{lodging.name} est trop petit pour votre groupe." if Catalog::LODGINGS[lodging.name][:beds] < sleepers

      "#{lodging.name} n'est plus libre à vos dates." if arrival && !availability.lodging_free?(lodging, arrival, formula.nights)
    end

    def phone_error
      return "Indiquez un numéro de téléphone." if text("phone").nil?

      "Ce numéro ne semble pas complet. Vérifiez le pays et les chiffres." unless Reservations::PhoneFormat.valid?(text("phone"))
    end
  end
end
