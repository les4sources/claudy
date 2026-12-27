module Maps
  # L'écran de la carte (`maps/show`) : ce que le moteur doit savoir pour
  # dessiner (`map`, contrat dans `utils/map_engine.d.ts`), et ce que le panneau
  # affiche autour.
  class ShellProps < BaseProps
    TERRANOVA_URL = "https://terranova.semisto.org/p/les-4-sources-jcmqywj24rjlga".freeze

    def initialize(base_layers:, base_layer:, layers:, date:, focus:, view:)
      super(view: view)
      @base_layers = base_layers
      @base_layer = base_layer
      @layers = layers
      @date = date
      @focus = focus
    end

    def to_h
      {
        map: (map if @base_layer),
        base_layers: @base_layers.map { |layer| base_layer(layer) },
        has_relief: @base_layer&.relief? || false,
        geoportail_groups: MapGeoportailLayer.grouped.map { |name, layers| { name: name, keys: layers.map(&:key) } },
        month: MapTask.month_name(Date.current.month).downcase,
        plant_filters: plant_filters,
        legend: MapFeature::ACCESS_LEVELS.map { |access, label| { label: label, color: MapFeature::ACCESS_COLORS.fetch(access) } },
        frames: frames,
        pages: pages
      }
    end

    private

    def map
      {
        tiles_url: "/map/tiles/#{@base_layer.key}/{kind}/{z}/{x}/{y}.png",
        bounds: @base_layer.leaflet_bounds || [],
        center: @base_layer.center || [],
        min_zoom: @base_layer.min_zoom || 12,
        max_zoom: @base_layer.max_zoom || 20,
        date: @date.iso8601,
        today: Date.current.iso8601,
        focus_feature: @focus[:feature],
        focus_plant: @focus[:plant],
        open_new_plant: @focus[:new_plant],
        read_only: !can_edit,
        # Le compteur « À placer » ; la carte le tient ensuite à jour.
        unplaced: Plant.alive.to_place.count,
        layers: ordered_layers.map { |layer| layer_props(layer) },
        geoportail: MapGeoportailLayer.all.map { |layer| geoportail(layer) },
        urls: urls
      }
    end

    # Les réseaux techniques d'abord (Michael, 2026-12-17), dans l'ordre eau,
    # électricité, gaz, ethernet ; puis les autres couches.
    def ordered_layers
      networks, others = @layers.partition(&:network?)
      MapLayer.sort_networks(networks) + others
    end

    def layer_props(layer)
      {
        id: layer.id.to_s,
        name: layer.name,
        kind: layer.kind,
        network: (layer.network if layer.network?),
        color: (layer.network_color if layer.network?)
      }
    end

    def geoportail(layer)
      layer.to_h.slice(:key, :name, :layers, :opacity, :z_index, :max_native_zoom, :info_service, :info_layers)
           .merge(url: layer.url, group: layer.group.to_s)
    end

    def base_layer(layer)
      {
        name: layer.name,
        captured_on: (I18n.l(layer.captured_on, format: "%m/%Y") if layer.captured_on),
        href: view.map_path(base_layer_id: layer.id),
        current: layer.id == @base_layer&.id
      }
    end

    def urls
      {
        features: view.map_features_path(format: :json),
        new_feature: view.new_map_feature_path,
        occupancy: view.map_occupancy_path(format: :json),
        venue: view.map_venue_path(id: "__ID__"),
        current_tasks: view.map_tasks_current_path(format: :json),
        plant: view.plant_path(id: "__ID__"),
        new_plant: view.new_plant_path,
        unplaced: view.unplaced_plants_path,
        place: view.place_plant_path(id: "__ID__"),
        unplace: view.unplace_plant_path(id: "__ID__"),
        unifi_devices: view.map_unifi_devices_path,
        search: view.map_search_path,
        sketches: view.map_sketches_path(format: :json),
        sketch: view.map_sketch_path(id: "__ID__", format: :json),
        sketch_strokes: view.strokes_map_sketch_path(id: "__ID__", format: :json),
        new_comment: (view.new_map_comment_path if can_edit),
        new_observation: (view.new_map_observation_path if can_edit),
        new_bioindicator: (view.new_map_bioindicator_path if can_edit)
      }
    end

    # Les listes et fiches que Rails remplit encore (Turbo Frames).
    def frames
      {
        venues_todo: view.map_venues_todo_path,
        observations: view.map_observations_path,
        bioindicators: view.map_bioindicators_path
      }
    end

    # Les filtres de la recherche dans les plantes, combinables.
    def plant_filters
      month_options = MapTask::MONTHS.map { |month| { value: month.to_s, label: MapTask.month_name(month) } }
      [
        { name: "health", label: "Santé", options: options(Plant::HEALTHS) },
        { name: "status", label: "Statut", options: options(Plant::STATUSES) },
        { name: "stratum", label: "Strate", options: options(Plant::STRATA) },
        { name: "zone", label: "Zone", options: Plant.zones.map { |zone| { value: zone, label: zone } } },
        { name: "harvest_month", label: "Se récolte en", options: month_options },
        { name: "task_month", label: "A une tâche en", options: month_options }
      ]
    end

    # Le pied du panneau : les pages annexes de la carte, et la carte publique
    # du lieu sur Terranova.
    def pages
      [
        { label: "Carnet", href: view.map_carnet_path },
        { label: "Récoltes", href: view.map_recoltes_path },
        { label: "Plantes", href: view.map_plantes_path },
        { label: "Espèces", href: view.map_especes_path },
        { label: "Biodiversité", href: view.map_biodiversite_path },
        { label: "Relief 3D", href: view.map_relief_path },
        { label: "Terranova", href: ENV.fetch("TERRANOVA_MAP_URL", TERRANOVA_URL), external: true }
      ]
    end
  end
end
