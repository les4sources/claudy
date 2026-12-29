module Maps
  module Sheets
    # Un relevé de biodiversité, à créer (`lat`, `lng`) ou déjà posé.
    class Observation < Base
      def to_h
        {
          kind: "observation",
          id: id,
          can_edit: can_edit,
          url: persisted? ? view.map_observation_path(record) : view.map_observations_path,
          remove_url: (view.map_feature_path(record) if persisted?),
          point: point,
          title: persisted? ? record.species_common : "Nouveau relevé",
          values: values,
          max_length: MapFeatureObservation::SPECIES_MAX_LENGTH,
          today: Date.current.iso8601,
          realms: options(MapFeatureObservation::REALMS),
          observers: observers,
          suggestions_url: view.map_observation_species_path(format: :json),
          imported: (imported if record.imported?),
          photos: photos(alt: record.species_common || "Relevé"),
          remote_photos: remote_photos,
          accept: accept,
          max_size: max_size,
          audit: persisted? ? audit("Relevé saisi", updated: "Modifié") : []
        }
      end

      private

      def point
        lng, lat = Array(record.geometry.to_h["coordinates"])
        { lat: lat, lng: lng }
      end

      def values
        properties = record.properties.to_h
        {
          realm: record.realm, species_common: record.species_common, species_latin: record.species_latin,
          observed_on: properties["observed_on"], count: record.observation_count, observer_id: record.observer_id,
          description: record.description_i18n.to_h["fr"]
        }.transform_values(&:to_s)
      end

      def observers
        return [] if record.imported?

        User.all.map { |user| { value: user.id.to_s, label: user.display_name } }
            .sort_by { |option| I18n.transliterate(option[:label].downcase) }
      end

      # Venu d'observations.be : d'où, par qui, combien de photos là-bas.
      def imported
        { observer: record.observer_name.presence, photos_count: record.properties.to_h["photos_count"].to_i,
          url: record.source_url.presence }
      end

      # Restées sur observations.be : on les montre, on ne les retire pas.
      def remote_photos
        return [] unless persisted?

        record.remote_photo_urls.map { |url| { id: url, url: url, thumb_url: url, alt: record.species_common || "Relevé" } }
      end
    end
  end
end
