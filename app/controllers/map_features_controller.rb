# Les objets de la carte (epic #348, phase 2).
#
# Deux publics pour le même contrôleur : la carte elle-même, qui lit et écrit
# les GÉOMÉTRIES en JSON (chargement d'une couche, sommets déplacés, objet
# supprimé), et la fiche latérale (React, format `sheet`, `MapSheetResponse`),
# qui édite le reste (nom, description, consigne, photos).
#
# Supprimer = soft-delete : un objet effacé par erreur se retrouve dans
# PaperTrail et dans la table.
class MapFeaturesController < InertiaController
  include MapSheetResponse

  access_section :map

  before_action :get_feature, only: %i[show update destroy destroy_photo]

  # GET /map/features.json?layer_id=… — une `FeatureCollection` GeoJSON.
  def index
    layer = MapLayer.find(params.require(:layer_id))
    features = layer.map_features.ordered.with_attached_photos.includes(:map_layer, { plant: :plant_species }, :map_comments, map_feature_venues: :venue)
    render json: { type: "FeatureCollection", features: features.map(&:as_geojson) }
  end

  def show
    respond_to do |format|
      format.sheet { render_sheet(@feature) }
      format.json { render json: @feature.as_geojson }
      format.html { redirect_to map_path(feature: @feature.id) }
    end
  end

  # La fiche d'un objet qu'on vient de dessiner : la carte garde la géométrie,
  # rien n'est enregistré avant « Enregistrer ».
  def new
    return if left_for_map?

    layer = MapLayer.find(params.require(:layer_id))
    @feature = layer.map_features.new(feature_kind: params[:feature_kind].presence || "point", geometry: {})
    render_sheet(@feature)
  end

  def create
    @feature = MapLayer.find(feature_params[:map_layer_id]).map_features.new(created_by: current_user)
    assign_feature
    if @feature.save
      respond_saved(:created)
    else
      respond_invalid
    end
  end

  def update
    assign_feature
    if @feature.save
      respond_saved(:ok)
    else
      respond_invalid
    end
  end

  def destroy
    @feature.soft_delete!(validate: false)
    respond_to do |format|
      format.json { head :no_content }
      format.sheet { render_sheet(nil, event: deleted_event(@feature)) }
    end
  end

  # Retire UNE photo de la galerie.
  def destroy_photo
    @feature.photos.find(params[:photo_id]).purge_later
    @feature.reload
    render_sheet(@feature)
  end

  private

  def get_feature
    @feature = MapFeature.find(params[:id])
  end

  def feature_params
    params.require(:map_feature).permit(:map_layer_id, :feature_kind, :geometry, :name, :description,
                                        :name_en, :name_nl, :description_en, :description_nl, :access, :icon,
                                        :management_notes, :node_type, :instructions, :equipment, :gauge, :water_source,
                                        :unifi_device_id, photos: [], venue_keys: [])
  end

  # `name` et `description` sont le FRANÇAIS ; l'anglais et le néerlandais
  # (couche Accueil, phase 4) arrivent par `name_en`, `description_nl`… Chaque
  # langue ne touche que sa propre clé : les autres restent en place.
  def assign_feature
    attrs = feature_params
    # Une chaîne illisible reste une chaîne : la validation du modèle la refuse.
    @feature.geometry = parse_json(attrs[:geometry]) || attrs[:geometry] if attrs.key?(:geometry)
    @feature.feature_kind = attrs[:feature_kind].presence || @feature.feature_kind.presence ||
                            MapFeature.kind_for_geometry(@feature.geometry)
    MapFeature::LOCALES.each do |locale|
      suffix = locale == "fr" ? "" : "_#{locale}"
      assign_translation(:name_i18n, locale, attrs["name#{suffix}"]) if attrs.key?("name#{suffix}")
      assign_translation(:description_i18n, locale, attrs["description#{suffix}"]) if attrs.key?("description#{suffix}")
    end
    # Nature d'une zone et icône d'un point d'accueil ; type de nœud, calibre
    # et équipement d'un réseau (phase 9) : un choix vide les retire.
    %w[access icon node_type gauge equipment water_source].each do |key|
      @feature.properties = @feature.properties.to_h.merge(key => attrs[key].presence).compact if attrs.key?(key)
    end
    # Un nœud qui cesse d'être un robinet perd l'origine de son eau (le champ,
    # masqué, part quand même avec la fiche).
    @feature.properties = @feature.properties.to_h.except("water_source") if @feature.node? && !@feature.tap?
    # L'équipement UniFi lié à un nœud Ethernet (phase 10) : un choix vide le délie.
    if attrs.key?(:unifi_device_id)
      @feature.properties = @feature.properties.to_h.merge("unifi_device_id" => attrs[:unifi_device_id].to_s.strip.presence).compact
    end
    # La consigne d'un nœud de réseau (phase 9) : « quart de tour vers la droite ».
    if attrs.key?(:instructions)
      @feature.properties = @feature.properties.to_h.merge("instructions" => attrs[:instructions].to_s.strip.presence).compact
    end
    if attrs.key?(:management_notes)
      @feature.properties = @feature.properties.to_h.merge("management_notes" => attrs[:management_notes].to_s.strip)
    end
    # Les gîtes et salles que l'objet représente (couche des lieux, phase 3 ;
    # plusieurs depuis l'issue #370). La fiche envoie toujours une valeur vide
    # en plus des cases : tout décocher retire tous les lieux.
    @feature.venue_keys = attrs[:venue_keys] if attrs.key?(:venue_keys)
    attach_photos(@feature, attrs[:photos])
  end

  def assign_translation(column, locale, value)
    @feature.public_send("#{column}=", @feature.public_send(column).to_h.merge(locale => value.to_s.strip))
  end

  def parse_json(value)
    return value unless value.is_a?(String)

    JSON.parse(value)
  rescue JSON::ParserError
    nil
  end

  def respond_saved(status)
    respond_to do |format|
      format.json { render json: @feature.as_geojson, status: status }
      format.sheet { render_sheet(@feature, event: saved_event(@feature), notice: "Enregistré.", status: status) }
    end
  end

  def respond_invalid
    respond_to do |format|
      format.json { render json: { errors: @feature.errors.full_messages }, status: :unprocessable_entity }
      format.sheet { refuse_sheet(@feature.errors.full_messages) }
    end
  end
end
