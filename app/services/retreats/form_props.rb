module Retreats
  # Tout ce que la page affiche : le catalogue, les jours pris et les tarifs
  # indiqués sur les cartes. Le prix, lui, vient toujours de `Estimate`.
  class FormProps
    def initialize(availability)
      @availability = availability
    end

    def to_h
      {
        formulas: Catalog::FORMULAS.map(&:to_h),
        first_day: @availability.from, last_day: @availability.to,
        lodgings: Catalog.lodgings.map { |lodging| lodging_props(lodging).merge(Catalog::LODGINGS[lodging.name]) },
        tiny: tiny_props,
        halls: Catalog::HALLS.map { |key, hall| hall.merge(id: key, busy: @availability.hall_days(key)) },
        experiences: experiences,
        moments: Catalog::MOMENTS.map { |id, label| { id: id, label: label } },
        meals: PublicFoodOffer.visible? ? Catalog::MEALS.map { |id, label| { id: id, label: label } } : [],
        organization_types: Catalog::ORGANIZATION_TYPES,
        countries: countries
      }
    end

    # Repris par le formulaire des stages (`Workshops::FormProps`).
    def lodging_props(lodging)
      { id: lodging.id, name: lodging.name, busy: @availability.nights(lodging), closed: @availability.closed(lodging) }
    end

    def countries = Reservations::BillingCheck::COUNTRIES.map { |code, name| { value: code, label: name } }

    # La clé absente = l'activité n'existe pas (encore) dans Claudy.
    def experiences
      Catalog::EXPERIENCES.keys.filter_map { |key|
        experience = Catalog.experience(key)
        next unless experience

        [key, { name: experience.name, max: Catalog::EXPERIENCE_MAX[key], price_cents: experience.price_cents.to_i,
                fixed_cents: experience.fixed_price_cents.to_i,
                minimum_cents: experience.minimum_price_cents.to_i, caution_cents: (Catalog::DISC_CAUTION_CENTS if key == :disc) }]
      }.to_h
    end

    private

    def tiny_props
      tiny = Catalog.tiny_house
      tiny && lodging_props(tiny).merge(night_cents: Pricing::Catalog.lodging_from_night_cents(tiny.name))
    end
  end
end
