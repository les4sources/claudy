# La carte du domaine (epic #348, phase 1).
#
# 15 hectares dont tout ce qu'on sait vit ailleurs : une carte papier, une
# orthophoto chez un tiers, une base Notion, et la mémoire des gens. Cette page
# est l'endroit où tout ça se rassemble : le fond de carte (phase 1), puis les
# couches typées et leurs objets (phase 2 : la Gestion), la carte du jour
# (phase 3), phase après phase.
class MapsController < InertiaController
  access_section :map
  def show
    # La carte interne dans la nouvelle interface (2026-12-22) : l'ancienne
    # interface coupée, /map ouvre la carte de Claudy (réseaux, notes vocales,
    # plantes) dans la coquille v2 ; Terranova reste en lien, en pied de panneau.
    # Avant, la v2 montrait Terranova en iframe (`maps/v2/terranova`, 2026-10-24).
    base_layers = MapBaseLayer.ordered.to_a
    base_layer = MapBaseLayer.find_by(id: params[:base_layer_id]) || MapBaseLayer.default_layer
    # Les couches des lieux (phase 3, la carte du jour), de Gestion (phase 2) et
    # d'Accueil (phase 4, la carte des hôtes) existent toujours. Les autres
    # couches uniques naîtront avec leur phase.
    MapLayer.for_kind(:venues)
    MapLayer.for_kind(:management)
    MapLayer.for_kind(:welcome)
    # Les plantes nourricières (phase 7).
    MapLayer.for_kind(:plants)
    # Les réseaux (phase 9) : Eau, Électricité, Ethernet, Gaz.
    MapLayer.ensure_networks!
    # Les commentaires en fil (phase 11) : active, la couche fait du clic sur la
    # carte un nouveau commentaire.
    MapLayer.for_kind(:comments)
    # La biodiversité (phase 13) : active, la couche fait du clic sur la carte
    # un nouveau relevé.
    MapLayer.for_kind(:biodiversity)
    # Les plantes bio-indicatrices : active, la couche fait du clic sur la
    # carte un nouveau relevé photo, à analyser.
    MapLayer.for_kind(:bioindicators)
    render inertia: Maps::ShellProps.new(
      base_layers: base_layers, base_layer: base_layer, layers: MapLayer.ordered.to_a,
      date: parse_date(params[:date]), focus: focus, view: helpers
    ).to_h
  end

  # GET /map/search?mode=<kind>&q=…[&layer_id=…][&date=…][&health=…&status=…
  #   &stratum=…&zone=…&harvest_month=…&task_month=…]
  # → { mode, count, feature_ids } (phase 14). Un mode inconnu est un 422 : la
  # carte n'envoie que les kinds de ses couches.
  def search
    mode = params[:mode].to_s
    unless Maps::Search.supported?(mode)
      return render json: { error: "Mode de recherche inconnu" }, status: :unprocessable_content
    end

    filters = params.slice(*Maps::Search::PLANT_FILTERS).permit(*Maps::Search::PLANT_FILTERS).to_h
    ids = Maps::Search.new(mode: mode, query: params[:q], filters: filters, date: parse_date(params[:date]),
                           layer_id: params[:layer_id].to_s[/\A\d+\z/]).feature_ids
    render json: { mode: mode, count: ids.size, feature_ids: ids }
  end

  private

  # Ce que la carte montre en arrivant. `?feature=<id>` (phase 6, lien du
  # carnet) : centrée sur l'objet, fiche ouverte. `?plant=<id>` (phase 7, liens
  # des récoltes et de la liste) : la fiche d'une plante ; placée, la carte se
  # centre sur son point.
  # `?plant=new` : la fiche « Nouvelle plante ». Seul l'id d'un objet VIVANT
  # part vers la page ; un id inconnu, supprimé ou illisible est ignoré.
  def focus
    plant_id, point_id = Plant.where(id: params[:plant].to_s[/\A\d+\z/]).pick(:id, :map_feature_id)
    {
      feature: point_id || MapFeature.where(id: params[:feature].to_s[/\A\d+\z/]).pick(:id),
      plant: (plant_id unless point_id),
      new_plant: params[:plant] == "new"
    }
  end

  def parse_date(value)
    Date.iso8601(value.to_s)
  rescue Date::Error
    Date.current
  end

  # La carte prend tout l'écran (`layouts/application`).
  def set_presenters
    @map_view = true
  end
end
