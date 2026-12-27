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

    def bioindicators(records:, filters:, total:, to_analyze:, ids:)
      {
        rows: records.map { |record| bioindicator(record) },
        ids: ids,
        total: total,
        to_analyze: to_analyze,
        filtered: filters.values.any?,
        choices: { status: options(MapFeatureBioindicator::BIOINDICATOR_STATUSES), indicator: options(BioindicatorVocabulary::INDICATORS) }
      }
    end

    # Les plantes qui attendent leur point, dans l'ordre des numéros.
    def unplaced(plants:, total:, zones:)
      {
        rows: plants.map do |record|
          plant(record).merge(detail: [record.plant_species&.name, record.plant_variety&.name, record.zone].compact_blank.join(" · ").presence || "Espèce inconnue")
        end,
        total: total,
        zones: choices(zones)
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

    def bioindicator(record)
      date = record.properties.to_h["observed_on"]
      count = record.photos.size
      {
        id: record.id,
        agronomy: record.analysis_agronomy,
        title: record.bioindicator_title,
        indicators: record.analysis_indicators.first(2).pluck(:label).join(" · ").presence,
        detail: [date && short_day(Date.iso8601(date)), record.bioindicator_status_label, "#{count} photo#{'s' if count > 1}"].compact.join(" · ")
      }
    end

    def short_day(date) = view.l(date, format: "%-d %B %Y").sub(/\A1 /, "1er ")

    def choices(values) = values.map { |value| { value: value, label: value } }
  end
end
