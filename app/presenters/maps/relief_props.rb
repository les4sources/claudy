module Maps
  # Le relief 3D (`map_reliefs/show`) : ce que le moteur va lire et dessiner
  # (contrat dans `utils/map_relief_engine.d.ts`). `relief` est vide tant que le
  # modèle de terrain n'est pas installé.
  class ReliefProps < BaseProps
    # Les couches dont les objets se dessinent sur le relief : les lieux, la
    # gestion, l'accueil et les réseaux. Plantes, commentaires et relevés sont des
    # nuées de points qui masqueraient l'eau.
    OVERLAY_KINDS = %w[venues management welcome network].freeze

    def initialize(terrain:, view:)
      super(view: view)
      @terrain = terrain
      @meta = terrain.metadata
    end

    def to_h
      {
        relief: (relief if @terrain.installed?),
        can_edit: can_edit,
        map_url: view.map_path,
        downloaded_on: (view.l(downloaded_on, format: :long) if downloaded_on),
        today: Date.current.iso8601
      }
    end

    private

    def relief
      {
        meta: @meta.slice("cols", "rows", "west", "north", "step", "cell_size_m", "z_min", "z_unit", "nodata"),
        surface_meta: (@meta["surface"] || {}).slice("z_min", "z_unit"),
        # L'emprise du domaine (le fond de carte), pour compter l'eau qu'on y garde.
        domain: MapBaseLayer.default_layer&.bounds,
        layers: MapLayer.where(kind: OVERLAY_KINDS).ordered.map { |layer| { id: layer.id, kind: layer.kind } },
        # Les plantes nourricières placées, dessinées en 3D (repères ou à maturité).
        plants_layer: MapLayer.find_by(kind: "plants")&.id,
        urls: urls
      }
    end

    # L'adresse d'un fichier porte la date du téléchargement : un an de cache
    # sans risque (`MapReliefsController::CACHE_CONTROL`).
    def urls
      version = { v: @meta["fetched_at"].to_s }
      {
        grid: view.map_relief_grid_path(version),
        texture: (view.map_relief_texture_path(version) if @terrain.texture?),
        surface: (view.map_relief_surface_path(version) if @terrain.surface?),
        landcover: (view.map_relief_landcover_path(version) if @terrain.landcover?),
        features: view.map_features_path(format: :json),
        designs: view.map_designs_path(format: nil)
      }
    end

    def downloaded_on
      Time.zone.parse(@meta["fetched_at"].to_s)&.to_date
    end
  end
end
