module Maps
  # Les listes sous une couche du panneau de la carte. `ids` : les relevés
  # retenus par le filtre, seuls montrés par la carte ; `nil` sans filtre.
  class ListsProps < BaseProps
    def observations(records:, observers:, filters:, species_count:, total:, species_options:, years:, ids:)
      {
        rows: records.map { |record| observation(record, observers[record.observer_id]) },
        ids: ids,
        total: total,
        species_count: species_count,
        filtered: filters.values.any?,
        choices: { realm: options(MapFeatureObservation::REALMS), species: choices(species_options), year: choices(years) }
      }
    end

    private

    def observation(record, observer)
      date = record.observed_on
      {
        id: record.id,
        realm: record.realm,
        realm_label: record.realm_label,
        title: [record.species_common, ("×\u00a0#{record.observation_count}" if record.observation_count)].compact.join(" "),
        latin_name: record.species_latin.presence,
        detail: [date && short_day(date), observer&.display_name || record.observer_name, ("observations.be" if record.imported?)].compact.join(" · ")
      }
    end

    def short_day(date) = view.l(date, format: "%-d %B %Y")

    def choices(values) = values.map { |value| { value: value, label: value } }
  end
end
