module Maps
  # Les relevés de biodiversité, du plus récent au plus ancien
  # (`MapObservationsController#page`).
  class ObservationsProps < BaseProps
    def page(observations:, observers:, filters:, species_count:, total:, species_options:, years:)
      {
        observations: observations.map { |record| observation(record, observers[record.observer_id]) },
        species_count: species_count,
        total: total,
        realms: [[nil, "Tout"], *MapFeatureObservation::REALMS].map do |key, label|
          { label: label, href: view.map_biodiversite_path(filters.merge(realm: key).compact), current: filters[:realm] == key }
        end,
        species: filters[:species],
        year: filters[:year],
        filtered: filters.values.any?,
        choices: { species: choices(species_options), years: choices(years) },
        urls: { clear: view.map_biodiversite_path, map: view.map_path }
      }
    end

    private

    def observation(record, observer)
      {
        id: record.id,
        url: view.map_path(feature: record.id),
        realm: record.realm,
        realm_label: record.realm_label,
        species: record.species_common,
        latin_name: record.species_latin.presence,
        count: record.observation_count,
        date: record.observed_on && view.l(record.observed_on, format: "%-d %B %Y"),
        observer: observer&.display_name || record.observer_name,
        imported: record.imported?
      }
    end

    def choices(values) = values.map { |value| { value: value, label: value } }
  end
end
