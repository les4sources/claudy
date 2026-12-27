module Maps
  # Le calendrier des récoltes (`HarvestCalendarController#index`) : par mois, ce
  # qui se cueille, les plantes d'une même espèce regroupées.
  class HarvestCalendarProps < BaseProps
    def page(groups:, part:, zone:, zones:)
      {
        months: months { |month| { count: groups[month].flat_map(&:plants).uniq.size, groups: groups[month].map { |g| group(g) } } },
        current_month: Date.current.month,
        parts: [[nil, "Tout"], *PlantHarvestWindow::PARTS].map do |key, label|
          { label: label, href: view.map_recoltes_path(part: key, zone: zone), current: part == key }
        end,
        part_labels: parts,
        zones: zones.map { |name| { value: name, label: name } },
        zone: zone
      }
    end

    private

    def group(group)
      { key: group.key, title: group.title, part: group.part, plants: group.plants.map { |record| plant(record) } }
    end
  end
end
