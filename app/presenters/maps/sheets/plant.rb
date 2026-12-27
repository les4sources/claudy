module Maps
  module Sheets
    # Une plante nourricière : son dossier, puis (une fois créée) récolte, notes
    # datées, tâches et ce qui la pose sur la carte.
    class Plant < Base
      FIELDS = %i[name zone status health production stratum habit population nursery stock_type plant_count notion_url
                  planted_on planted_year altitude mature_height mature_spread notes].freeze

      def to_h
        {
          kind: "plant",
          id: id,
          can_edit: can_edit,
          url: persisted? ? view.plant_path(record) : view.plants_path,
          title: record.display_name.presence || "Nouvelle plante",
          head: head,
          values: values,
          choices: choices,
          suggestions: { zones: ::Plant.zones, nurseries: ::Plant.where.not(nursery: nil).distinct.order(:nursery).pluck(:nursery) },
          species_id: record.plant_species_id,
          species_url: view.map_species_path(format: :json),
          varieties_url: view.map_species_varieties_path(id: "__ID__", format: :json),
          identify_url: (view.identify_plants_path if PlantNet::Client.configured?),
          mature: mature,
          photos: photos(alt: record.display_name.presence || "Plante"),
          accept: accept,
          harvest: (harvest if persisted?),
          notes: (dated_notes if persisted?),
          tasks: (tasks if persisted?),
          placement: (placement if persisted?),
          audit: persisted? ? audit("Ajoutée", updated: "Modifiée") : []
        }
      end

      private

      def photo_path(photo) = view.photo_plant_path(record, photo_id: photo.id)

      def head
        species = record.plant_species
        {
          number: record.number_label,
          species: [species&.name, record.plant_variety&.name].compact.join(" · ").presence,
          latin_name: species&.latin_name.presence,
          status: record.status_label,
          health: record.health,
          health_label: record.dead? ? "Morte" : (record.health_label || "Santé inconnue"),
          dead: record.dead?,
          stratum: record.stratum,
          stratum_label: record.stratum_label,
          zone: record.zone
        }
      end

      def values
        FIELDS.index_with { |field| plain(record.public_send(field)) }.merge(
          number: record.number_label.to_s,
          species_name: record.plant_species&.name.to_s,
          variety_name: record.plant_variety&.name.to_s,
          purchase_price: view.plant_price_in_euros(record).to_s
        )
      end

      def plain(value) = value.is_a?(BigDecimal) ? value.to_s("F").delete_suffix(".0") : value.to_s

      def choices
        {
          statuses: options(::Plant::STATUSES), healths: options(::Plant::HEALTHS), productions: options(::Plant::PRODUCTIONS),
          strata: options(::Plant::STRATA), habits: options(::Plant::HABITS), populations: options(::Plant::POPULATIONS),
          stock_types: options(::Plant::STOCK_TYPES)
        }
      end

      # Vides, les dimensions adultes viennent de l'espèce et de la strate : on
      # les montre en exemple.
      def mature
        record.mature_dimensions.slice(:height, :spread).transform_values do |value|
          view.number_with_precision(value, precision: 1, strip_insignificant_zeros: true)
        end
      end

      def harvest
        species = record.plant_species
        {
          windows: windows(record.harvest_windows_effective),
          inherited: record.harvest_windows_inherited?,
          species: (species.name if species && species.harvest_windows.any?),
          parts: parts,
          url: view.plant_harvest_path(record),
          customize_url: view.customize_plant_harvest_path(record)
        }
      end

      def dated_notes
        {
          create_url: view.plant_map_notes_path(record),
          today: Date.current.iso8601,
          list: record.map_notes.includes(:author).map do |note|
            { id: note.id, date: day(note.noted_on), author: note.author&.display_name, body: note.body,
              url: view.plant_map_note_path(record, note) }
          end
        }
      end

      def placement
        { feature_id: record.map_feature_id, placed: record.placed?, dead: record.dead?,
          unplace_url: (view.unplace_plant_path(record) if record.placed?) }
      end
    end
  end
end
