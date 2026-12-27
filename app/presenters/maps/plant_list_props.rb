module Maps
  # Toutes les plantes du domaine, en liste (`PlantsController#index`).
  class PlantListProps < BaseProps
    HEALTH = { "healthy" => "ok", "worrying" => "todo", "sick" => "no" }.freeze

    def page(plants:, counts:, filters:, zones:)
      {
        plants: plants.map { |record| row(record) },
        counters: counters(counts, filters),
        total: counts[:total],
        to_place: counts[:to_place],
        filters: filters,
        filtered: filters.values.any?,
        choices: {
          status: options(Plant::STATUSES),
          health: options(Plant::HEALTHS),
          zone: zones.map { |name| { value: name, label: name } },
          stratum: options(Plant::STRATA)
        },
        can_edit: can_edit,
        # La fiche s'ouvre sur la carte : c'est là qu'on pose la plante ensuite.
        urls: { clear: view.map_plantes_path, new: view.map_path(plant: "new") }
      }
    end

    private

    # Les compteurs portent sur tout le domaine et filtrent d'un clic.
    def counters(counts, filters)
      active = filters.compact
      [
        { key: "total", label: "Plantes", params: {} },
        { key: "placed", label: "Sur la carte", params: { placed: "yes" } },
        { key: "to_place", label: "À placer", params: { placed: "no" } },
        { key: "dead", label: "Mortes", params: { status: "dead" } }
      ].map do |counter|
        { key: counter[:key], label: counter[:label], value: counts[counter[:key].to_sym],
          href: view.map_plantes_path(counter[:params]), current: active == counter[:params] }
      end
    end

    def row(record)
      plant(record).merge(
        species: record.species_and_variety_name,
        zone: record.zone,
        status: record.status_label,
        health_status: record.health_label && { kind: HEALTH.fetch(record.health), label: record.health_label }
      )
    end
  end
end
