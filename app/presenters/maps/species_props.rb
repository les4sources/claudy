module Maps
  # Le catalogue des espèces et la fiche d'une espèce (`PlantSpeciesController`).
  class SpeciesProps < BaseProps
    # Les expositions proposées d'office ; une valeur importée hors liste reste
    # affichée et cochée.
    EXPOSURES = %w[Soleil Mi-ombre Ombre].freeze
    TEXTS = %i[name latin_name family hardiness height spread common_names wikipedia_url notes].freeze

    def list(species:, query:, plant_counts:, unplaced_counts:)
      {
        query: query.to_s,
        parts: parts,
        species: species.map do |record|
          {
            id: record.id, name: record.name, latin_name: record.latin_name, family: record.family,
            url: view.map_espece_path(record), windows: windows(record.harvest_windows),
            plants: plant_counts[record.id].to_i, to_place: unplaced_counts[record.id].to_i
          }
        end
      }
    end

    def sheet(species, plants:, varieties:, variety_counts:)
      alive = plants.reject(&:dead?)
      {
        species: TEXTS.index_with { |field| species.public_send(field).to_s }.merge(
          exposure: Array(species.exposure), edible_parts: Array(species.edible_parts)
        ),
        choices: { exposure: known(EXPOSURES, species.exposure), edible_parts: known(PlantHarvestWindow::PARTS.values, species.edible_parts) },
        parts: parts,
        windows: windows(species.harvest_windows),
        # Les plantes sans calendrier propre suivent celui de l'espèce.
        following: species.plants.alive.where.missing(:harvest_windows).count,
        varieties: varieties.map do |variety|
          { id: variety.id, name: variety.name, plants: variety_counts[variety.id].to_i, url: view.map_espece_variety_path(species, variety) }
        end,
        plants: plants.map { |record| plant(record).merge(detail: detail(record)) },
        alive: alive.size,
        to_place: alive.count { |record| record.map_feature_id.nil? },
        can_edit: can_edit,
        urls: {
          index: view.map_especes_path,
          update: view.map_espece_path(species),
          harvest: view.map_espece_harvest_path(species),
          varieties: view.map_espece_varieties_path(species)
        }
      }
    end

    private

    def known(offered, chosen) = (offered + Array(chosen)).uniq

    # « À placer » a déjà son étiquette sur la ligne.
    def detail(record)
      status = record.status_label unless record.status == "to_place"
      [record.plant_variety&.name, record.zone, status].compact_blank.join(" · ")
    end
  end
end
