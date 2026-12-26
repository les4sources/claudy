module Workshops
  # Les choix d'un groupe en stage, tels que la page les envoie, bornés et
  # vérifiés : même contrat que `Retreats::Selection`, avec les règles des
  # stages (week-ends permis, tentes, draps en option, cuisine pro).
  class Selection
    def initialize(params, availability: Retreats::Availability.new)
      @params = params.to_h.deep_stringify_keys
      @availability = availability
    end

    attr_reader :availability

    def formula = @formula ||= Catalog.formula(@params["formula"]) || Catalog.formula("weekend")
    def nights = formula.nights || number("nights", Catalog::FREE_NIGHTS.min, Catalog::FREE_NIGHTS.max)
    def duration = formula.nights ? formula.title : "Un séjour de #{nights} #{'nuit'.pluralize(nights)}"
    def overnight? = nights.positive?
    def flexible? = @params["mode"] == "flexible"

    def people = number("people", formula.min, formula.max)
    def leaders = number("leaders", 0, people)
    def children = number("children", 0, people)
    # Au gîte, puis sous tente ; les autres rentrent dormir chez eux.
    def sleepers = overnight? ? number("sleepers", 1, [people, Catalog::MAX_BEDS].min) : 0
    def campers = overnight? ? number("campers", 0, [people - sleepers, Catalog::MAX_CAMPERS].min) : 0

    # La tiny house pour l'animation : elle prend jusqu'à 2 des personnes logées,
    # le gîte n'a plus qu'à accueillir les autres.
    def tiny_house = overnight? && truthy?(@params["tiny"]) ? (@tiny_house ||= Retreats::Catalog.tiny_house) : nil
    def tiny_guests = tiny_house ? [leaders.clamp(1, Catalog::TINY_BEDS), sleepers].min : 0
    def lodging_guests = sleepers - tiny_guests

    def margin = flexible? ? 0 : number("margin", 0, Retreats::Catalog::MAX_MARGIN)

    def lodging
      return unless overnight?

      @lodging ||= Catalog.lodgings.find { |l| l.id == @params["lodging_id"].to_i }
    end

    def hall = Catalog::HALLS.key?(@params["hall"]) ? @params["hall"] : Catalog::HALLS.keys.first
    def evenings? = truthy?(@params["evenings"])

    # Avec Le Grand-Duc et les 2 salles, la cuisine pro ne coûte rien de plus :
    # l'ensemble est « La totale », moins chère. On la compte donc d'office,
    # sauf si elle est déjà prise.
    def kitchen? = truthy?(@params["kitchen"]) || full_package_ready?

    # Les choix pour louer « La totale » : 2 nuits au moins au Grand-Duc.
    def full_package? = full_package_lodging? && hall == "deux_salles" && kitchen?

    # Ces mêmes choix, passés à La totale ; nil quand elle n'est pas possible.
    def as_full_package
      return if !full_package_lodging? || full_package?

      candidate = self.class.new(@params.merge("hall" => "deux_salles", "kitchen" => true), availability: availability)
      candidate if arrival.nil? || candidate.spaces_free?
    end

    # L'arrivée choisie ; en « Je suis flexible », le premier créneau libre des
    # mois demandés, posé à titre provisoire pour que la demande ait une date.
    def arrival
      return @arrival if defined?(@arrival)

      @arrival = flexible? ? months_days.find { |day| free?(day) } : parse_date(@params["arrival"])
    end

    # Pour le prix seulement : une date plausible quand aucune n'est retenue.
    def pricing_arrival = arrival || months_days.first || (availability.from..availability.to).find { |day| allowed?(day) }

    def departure = arrival && arrival + nights
    def starts = overnight? && pricing_arrival&.friday? ? Catalog::FRIDAY_START : formula.starts

    def ends(departure = self.departure || pricing_arrival + nights)
      return evenings? ? "23:00" : "18:00" unless overnight?

      departure.sunday? ? "18:00" : "17:00"
    end

    def months = Array(@params["months"]).filter_map { |month| parse_date("#{month}-01") }.uniq.sort.first(12)

    def moment = Retreats::Catalog::MOMENTS.key?(@params["moment"]) ? @params["moment"] : "egal"

    # Les activités souhaitées : [{ key:, experience:, people:, day: }].
    def wishes
      @wishes ||= [donkeys_wish, wish(:tour, people), wish(:disc, number("disc_people", 1, Catalog::ACTIVITY_MAX))].compact
    end

    def disc? = wishes.any? { |wish| wish[:key] == :disc }

    def linen_single = linen("linen_single")
    def linen_double = linen("linen_double")

    def type = (Catalog::TYPES & [@params["type"]]).first
    def setups = Catalog::SETUPS & Array(@params["setups"]).map(&:to_s)
    def catering = Catalog::CATERING[@params["catering"]]
    def recurring = (Catalog::RECURRING & [@params["recurring"]]).first
    def organizer_type = (Catalog::ORGANIZER_TYPES & [@params["organizer_type"]]).first
    def shuttle? = truthy?(@params["shuttle"])
    def referral = Stay.referral_key(@params["referral"])
    def invoice? = truthy?(@params["invoice_requested"])

    def text(key) = @params[key].to_s.strip.presence
    def contact_name = [text("first_name"), text("last_name")].compact.join(" ")
    # Un·e indépendant·e n'a pas toujours de structure : le devis est à son nom.
    def organization = text("organization") || contact_name

    # Ce qui empêche d'envoyer la demande, par champ. Vide = tout va bien.
    def errors
      @errors ||= {
        type: ("Choisis le type de stage." if type.nil?),
        dates: date_error, lodging_id: lodging_error, tiny: tiny_error, campers: campers_error, hall: hall_error,
        kitchen: ("La cuisine pro n'est plus libre à tes dates." if arrival && kitchen? && !space_free?(Catalog::KITCHEN)),
        first_name: ("Indique ton prénom." if text("first_name").nil?),
        email: ("Indique une adresse e-mail valide." unless Customer.exploitable_email?(text("email"))),
        phone: phone_error
      }.compact
    end

    # Le panier que lisent le devis et l'enregistrement, comme /reservation.
    # `kitchen: false` ou une autre salle : le même panier, pour détailler le prix.
    def draft(arrival: self.arrival, kitchen: kitchen?, hall: self.hall)
      structure = text("organization")
      Reservations::Draft.new(
        arrival_date: arrival, departure_date: arrival && arrival + nights, arrival_time: starts, departure_time: ends,
        lodging_id: lodging&.id, extra_lodging_id: tiny_house&.id, adults: people - children, children: children, dogs_count: 0,
        space_slots: space_keys(kitchen, hall).index_with { periods(arrival) },
        campings: (campers.positive? ? [{ kind: "tente", people: campers, nights: nights }] : []),
        linen_single: linen_single, linen_double: linen_double,
        category: "workshop_retreat", referral: referral,
        customer_type: structure ? "organization" : "individual", organization_name: structure,
        group_name: text("name") || structure,
        first_name: text("first_name"), last_name: text("last_name"), email: text("email"), phone: text("phone"),
        invoice_requested: invoice?, billing_name: text("billing_name"), billing_vat: text("billing_vat"),
        billing_no_vat: truthy?(@params["billing_no_vat"]), billing_address: text("billing_address"),
        billing_zip: text("billing_zip"), billing_city: text("billing_city"), billing_country: text("billing_country")
      )
    end

    # Ce que la page de remerciement relit : les choix, sans coordonnées ni texte libre.
    def summary
      @params.slice("type", "formula", "nights", "mode", "margin", "months", "moment", "people", "leaders", "children",
                    "sleepers", "campers", "lodging_id", "tiny", "linen", "linen_single", "linen_double", "hall", "evenings",
                    "catering", "donkeys", "donkeys_day", "tour", "disc", "disc_people")
             .merge("kitchen" => kitchen?, "arrival" => flexible? ? nil : arrival&.iso8601)
    end

    # Tranches de Vie cuisine encore ce vendredi-là : la cuisine est libre dès 18h.
    def kitchen_from_evening?(day = arrival) = overnight? && day.present? && availability.kitchen_friday_evenings.include?(day)

    def spaces_free?(day = arrival) = space_keys(kitchen?).all? { |key| space_free?(key, day) }

    private

    def truthy?(value) = ActiveModel::Type::Boolean.new.cast(value) || false
    def number(key, min, max) = @params[key].to_i.clamp(min, max)
    def linen(key) = overnight? && truthy?(@params["linen"]) ? number(key, 0, sleepers) : 0

    def parse_date(value)
      Date.iso8601(value.to_s)
    rescue Date::Error
      nil
    end

    def full_package_lodging?
      lodging&.name == Catalog::FULL_PACKAGE_LODGING && nights >= Pricing::FullPackage::MINIMUM_NIGHTS
    end

    def full_package_ready?
      full_package_lodging? && hall == "deux_salles" && (arrival_unknown? || space_free?(Catalog::KITCHEN))
    end

    # En flexible, la date dépend de ce qui est libre : ne pas tourner en rond.
    def arrival_unknown? = flexible? || arrival.nil?

    def space_keys(kitchen, hall = self.hall) = Retreats::Catalog.hall_spaces(hall) + (kitchen ? [Catalog::KITCHEN] : [])

    # Le jour d'arrivée d'un vendredi, la cuisine ne se prend que le soir.
    def space_free?(key, day = arrival)
      days = (day..day + nights).to_a
      days.shift if key == Catalog::KITCHEN && kitchen_from_evening?(day)
      availability.hall_free?(key, days)
    end

    # Les espaces se louent du premier au dernier jour, jusqu'à 17h ce jour-là.
    # En soirée : si le groupe le demande, et toujours quand il arrive un
    # vendredi, où le forfait du week-end commence à 18h et comprend les soirées.
    def periods(arrival)
      friday = (arrival || pricing_arrival).friday?
      (0..nights).map do |day|
        next "soiree" if friday && day.zero? && overnight?
        next "journee" if day == nights && overnight?

        evenings? || (friday && day == 1) ? "journee_et_soiree" : "journee"
      end
    end

    # Le matin seulement, de 10h à 12h : jamais le jour d'arrivée avec nuit.
    def donkeys_wish
      wish(:donkeys, [people, Catalog::ACTIVITY_MAX].min)
        &.merge(day: overnight? ? number("donkeys_day", 1, nights) : 0, starts_at: Retreats::Catalog::DONKEYS_START)
    end

    def wish(key, count)
      return unless truthy?(@params[key.to_s])

      experience = Retreats::Catalog.experience(key)
      experience && { key: key, experience: experience, people: [count, people, Catalog::ACTIVITY_MAX].min }
    end

    def allowed?(day)
      return false unless day.between?(availability.from, availability.to)
      return allowed_moment?(day) unless overnight?
      return formula.arrivals.include?(day.wday) if formula.arrivals

      whole_weekends?(day)
    end

    def allowed_moment?(day)
      !flexible? || { "semaine" => day.on_weekday?, "weekend" => day.on_weekend? }.fetch(moment, true)
    end

    # Vendredi et samedi se louent ensemble (`Reservations::WeekendNightRule`).
    def whole_weekends?(day)
      stay = (day...day + nights).to_a
      stay.all? { |night| !Pricing::LodgingGrid.weekend_night?(night) || stay.include?(Pricing::LodgingGrid.weekend_partner(night)) }
    end

    def months_days
      @months_days ||= months.flat_map { |month| (month..month.end_of_month).select { |day| allowed?(day) } }
    end

    def free?(day)
      (lodging.nil? || availability.lodging_free?(lodging, day, nights)) && tiny_free?(day) && spaces_free?(day) && campers_problem(day).nil?
    end

    def campers_problem(day)
      return if campers.zero?
      return "Les tentes sont les bienvenues d'avril à octobre." unless (day...day + nights).all? { |night| Catalog.camping_night?(night) }

      "Il n'y a plus assez de place sous tente à tes dates." if CampingBooking.capacity_conflict_date(units: campers, from: day, to: day + nights)
    end

    def campers_error = arrival && campers_problem(arrival)

    def date_error
      if flexible?
        return "Choisis au moins un mois." if months.empty?

        "Rien n'est libre ces mois-là. Choisis un autre mois." if arrival.nil?
      elsif arrival.nil?
        "Choisis ton jour d'arrivée."
      elsif !arrival.between?(availability.from, availability.to)
        "Choisis une date à venir."
      elsif !allowed?(arrival)
        formula.arrivals ? "Ce jour d'arrivée ne va pas avec la durée choisie." : Catalog::WEEKEND_MESSAGE
      end
    end

    def lodging_error
      return unless overnight?
      return "Choisis un gîte." if lodging.nil?
      return "#{lodging.name} est trop petit pour ton groupe." if Catalog::LODGINGS[lodging.name][:beds] < lodging_guests

      "#{lodging.name} n'est plus libre à tes dates." if arrival && !availability.lodging_free?(lodging, arrival, nights)
    end

    def tiny_free?(day) = tiny_house.nil? || availability.lodging_free?(tiny_house, day, nights)
    def tiny_error = ("La tiny house n'est plus libre à tes dates." if arrival && !tiny_free?(arrival))

    def hall_error
      return "La #{Catalog::HALLS[hall][:name]} est trop petite pour ton groupe." if people > Catalog::HALLS[hall][:max]

      "Cette salle n'est plus libre à tes dates." if arrival && !space_free?(hall)
    end

    def phone_error
      return "Indique un numéro de téléphone." if text("phone").nil?

      "Ce numéro ne semble pas complet. Vérifie le pays et les chiffres." unless Reservations::PhoneFormat.valid?(text("phone"))
    end
  end
end
