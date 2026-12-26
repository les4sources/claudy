module Workshops
  # Tout ce que la page affiche : le catalogue, les jours pris et les tarifs
  # indiqués sur les cartes. Le prix, lui, vient toujours de `Estimate`.
  class FormProps
    def initialize(availability)
      @availability = availability
      @retreats = Retreats::FormProps.new(availability)
    end

    def to_h
      {
        types: Catalog::TYPES, formulas: Catalog::FORMULAS.map(&:to_h),
        max_nights: Catalog::FREE_NIGHTS.max, max_beds: Catalog::MAX_BEDS, max_campers: Catalog::MAX_CAMPERS,
        camping_months: Catalog::CAMPING_MONTHS.to_a,
        first_day: @availability.from, last_day: @availability.to,
        lodgings: Catalog.lodgings.map { |lodging| @retreats.lodging_props(lodging).merge(Catalog::LODGINGS[lodging.name]) },
        tiny: @retreats.tiny_props&.merge(beds: Catalog::TINY_BEDS),
        full_package_lodging: Catalog::FULL_PACKAGE_LODGING,
        halls: Catalog::HALLS.map { |key, hall| hall.merge(id: key, busy: @availability.hall_days(key)) },
        kitchen: { busy: @availability.hall_days(Catalog::KITCHEN), friday_evenings: @availability.kitchen_friday_evenings },
        setups: Catalog::SETUPS, catering: choices(Catalog::CATERING), recurring: Catalog::RECURRING,
        experiences: @retreats.experiences, moments: choices(Retreats::Catalog::MOMENTS),
        organizer_types: Catalog::ORGANIZER_TYPES,
        prices: { camping_cents: Pricing::Catalog.camping_per_person_night_cents("tente"),
                  linen_single_cents: Pricing::Catalog.linen_rate("single_bed"), linen_double_cents: Pricing::Catalog.linen_rate("double_bed") },
        countries: @retreats.countries
      }
    end

    private

    def choices(list) = list.map { |id, label| { id: id, label: label } }
  end
end
