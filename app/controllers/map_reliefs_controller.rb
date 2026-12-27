# Le relief du domaine en 3D et la simulation du ruissellement.
#
# La page ne porte que des réglages : le relief lui-même (MNT LiDAR du SPW) et
# l'ortho qui le drape sont des fichiers de `storage/map-terrain/`, installés
# par `rake map:terrain:import` (voir `Maps::Terrain`), que le navigateur lit en
# binaire. Axes d'écoulement, cuvettes et pluie se calculent chez lui.
class MapReliefsController < InertiaController
  access_section :map
  # Les fichiers changent seulement quand on relance l'import : leur URL porte
  # la date du téléchargement (`?v=`), donc un an de cache sans risque.
  CACHE_CONTROL = "private, max-age=31536000, immutable".freeze

  before_action :set_terrain

  def show
    render inertia: Maps::ReliefProps.new(terrain: @terrain, view: helpers).to_h
  end

  def grid
    return head :not_found unless @terrain.installed?

    response.set_header("Cache-Control", CACHE_CONTROL)
    send_file @terrain.grid_path, type: "application/octet-stream", disposition: "inline"
  end

  # Le modèle de surface : arbres, haies et toits compris. Il porte les ombres
  # et, moins le terrain, donne la hauteur de la végétation.
  def surface
    return head :not_found unless @terrain.surface?

    response.set_header("Cache-Control", CACHE_CONTROL)
    send_file @terrain.surface_path, type: "application/octet-stream", disposition: "inline"
  end

  # L'occupation du sol (un octet par maille) : ce que la pluie trouve en
  # tombant, et donc ce que le sol boit.
  def landcover
    return head :not_found unless @terrain.landcover?

    response.set_header("Cache-Control", CACHE_CONTROL)
    send_file @terrain.landcover_path, type: "application/octet-stream", disposition: "inline"
  end

  def texture
    return head :not_found unless @terrain.texture?

    response.set_header("Cache-Control", CACHE_CONTROL)
    send_file @terrain.texture_path, type: "image/jpeg", disposition: "inline"
  end

  private

  def set_terrain
    @terrain = Maps::Terrain.current
  end

  # Le relief prend tout l'écran (`layouts/application`).
  def set_presenters
    @map_view = true
  end
end
