module Maps
  module Sheets
    # Un objet dessiné : zone, chemin, point, gîte tracé, nœud ou tracé de réseau.
    class Feature < Base
      UNIFI_STATUSES = { "online" => "En ligne", "offline" => "Hors ligne", "unknown" => "Inconnu" }.freeze

      def to_h
        {
          kind: "feature",
          id: id,
          can_edit: can_edit,
          url: persisted? ? view.map_feature_path(record) : view.map_features_path,
          title: persisted? ? (record.display_name || "Objet sans nom") : "Nouvel objet",
          layer: { id: record.map_layer_id.to_s, kind: layer.kind, network: (layer.network if layer.network?),
                   label: layer.network? ? layer.name : layer.kind_label, color: (layer.network_color if layer.network?) },
          feature_kind: record.feature_kind,
          missing_translations: (layer.welcome? && persisted? ? record.missing_translations : []),
          values: values,
          venue_keys: record.venue_keys,
          choices: choices,
          unifi: (unifi if record.node? && layer.network == "ethernet" && record.unifi?),
          length: (record.length_in_meters&.round if record.line?),
          photos: photos(alt: record.display_name || "Objet de la carte"),
          accept: accept,
          tasks: (tasks if persisted? && layer.management?),
          voice_notes: (voice_notes if persisted? && record.voice_notes?),
          audit: persisted? ? audit("Créé", updated: "Modifié") : []
        }
      end

      private

      def layer = record.map_layer

      def values
        names = record.name_i18n.to_h
        descriptions = record.description_i18n.to_h
        {
          name: names["fr"], name_en: names["en"], name_nl: names["nl"],
          description: descriptions["fr"], description_en: descriptions["en"], description_nl: descriptions["nl"],
          management_notes: record.management_notes, instructions: record.instructions,
          node_type: record.node_type, water_source: record.water_source,
          equipment: record.equipment, unifi_device_id: record.unifi_device_id,
          gauge: record.gauge || MapFeature::DEFAULT_GAUGE,
          access: record.access.presence || "public", icon: record.icon
        }.transform_values(&:to_s)
      end

      # Les listes du formulaire ; celles d'une autre couche n'y sont pas.
      def choices
        {
          node_types: layer.network? ? options(layer.node_types) : [],
          water_sources: options(MapFeature::WATER_SOURCES),
          non_potable: MapFeature::NON_POTABLE_WATER_SOURCES,
          equipments: options(MapFeature::EQUIPMENTS),
          gauges: options(MapFeature::GAUGES),
          access: options(MapFeature::ACCESS_LEVELS),
          icons: options(MapFeature::WELCOME_ICONS),
          venues: layer.venues? ? venue_choices : []
        }
      end

      def venue_choices
        Maps::Venues.options_for(record).reject { |_, venues| venues.empty? }.map do |name, venues|
          { name: name, options: venues.map { |label, key| { value: key, label: label } } }
        end
      end

      # L'équipement lié et son statut en direct. Sans clé, ou quand l'API ne
      # répond pas, `reason` le dit : le lien enregistré n'est alors pas renvoyé.
      def unifi
        client = Unifi::Client.new
        return { reason: "clé API non configurée", devices: [], device: nil } unless client.configured?
        return { reason: "l’API UniFi ne répond pas", devices: [], device: nil } unless client.available?

        device = client.device(record.unifi_device_id)
        devices = client.devices.map { |found| { value: found.id, label: found.label } }
        if record.unifi_device_id && !device
          devices.unshift({ value: record.unifi_device_id, label: "Équipement introuvable (#{record.unifi_device_id})" })
        end
        { reason: nil, devices: devices, device: (unifi_device(device) if device) }
      end

      def unifi_device(device)
        status = device.status.presence_in(UNIFI_STATUSES.keys) || "unknown"
        { status: status, status_label: UNIFI_STATUSES.fetch(status), model: device.model, ip: device.ip,
          seen_at: (time(device.last_seen_at.in_time_zone) if device.last_seen_at) }
      end

      def voice_notes
        notes = record.map_notes.voice.includes(:author, audio_attachment: :blob).to_a
        {
          create_url: view.map_feature_voice_notes_path(record),
          list: notes.map do |note|
            { id: note.id, date: day(note.noted_on), at: time(note.created_at), author: note.author&.display_name,
              duration: note.duration_seconds&.round, body: note.body.presence, audio_url: view.url_for(note.audio),
              url: view.map_feature_voice_note_path(record, note) }
          end
        }
      end
    end
  end
end
