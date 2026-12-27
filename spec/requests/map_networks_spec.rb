require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Epic #348, phase 9 — les réseaux : nœuds (vannes, tableaux, switchs…) et
# tracés, par les endpoints existants des objets de la carte.
RSpec.describe "Carte du domaine — réseaux (epic #348, phase 9)", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers

  let(:user) { User.create!(email: "agent-reseaux@les4sources.be", password: "password123") }
  let(:water) { MapLayer.ensure_networks!.first }
  let(:point) { { "type" => "Point", "coordinates" => [4.905, 50.340] } }
  let(:line) { { "type" => "LineString", "coordinates" => [[4.905, 50.340], [4.906, 50.340]] } }
  let(:json) { { "Accept" => "application/json" } }

  before { sign_in user }

  it "la page carte garantit les quatre couches réseau, avec leur couleur" do
    MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                         bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
    get map_path
    expect(response).to have_http_status(:ok)
    expect(MapLayer.where(kind: "network").map(&:network)).to contain_exactly("water", "electric", "ethernet", "gas")
    networks = inertia.props[:map]["layers"].select { |layer| layer["kind"] == "network" }
    expect(networks.pluck("name")).to eq(%w[Eau Électricité Gaz Ethernet])
    expect(networks.first).to include("network" => "water", "color" => "#2563EB")
  end

  it "sert la fiche d'un nouveau nœud avec les types du réseau" do
    sheet_at(new_map_feature_path(layer_id: water.id, feature_kind: "node"))
    expect(sheet).to include("featureKind" => "node", "layer" => a_hash_including("network" => "water", "label" => "Eau", "color" => "#2563EB"))
    node_types = sheet["choices"]["nodeTypes"].pluck("label")
    expect(node_types).to include("Vanne", "Regard")
    expect(node_types).not_to include("Disjoncteur")
  end

  it "crée un nœud avec son type, sa consigne et son équipement" do
    post map_features_path, headers: sheet_format, params: {
      map_feature: { map_layer_id: water.id, feature_kind: "node", geometry: point.to_json, name: "Vanne du gîte",
                     node_type: "valve", instructions: "  Quart de tour vers la droite  ", equipment: "" }
    }
    expect(response).to have_http_status(:created)
    node = MapFeature.last
    expect(node.properties).to include("node_type" => "valve", "instructions" => "Quart de tour vers la droite")
    expect(node.properties).not_to have_key("equipment")
    expect(sheet["values"]).to include("instructions" => "Quart de tour vers la droite", "equipment" => "")
  end

  it "met à jour la consigne et l'équipement d'un nœud" do
    node = water.map_features.create!(feature_kind: "node", geometry: point, properties: { "node_type" => "valve" })
    patch map_feature_path(node), headers: sheet_format,
                                  params: { map_feature: { instructions: "Fermer la vanne rouge", equipment: "unifi" } }
    expect(node.reload.properties).to include("node_type" => "valve", "instructions" => "Fermer la vanne rouge",
                                              "equipment" => "unifi")
  end

  # Les répartiteurs d'abord classés en vannes se reclassent depuis la fiche.
  it "reclasse une vanne en répartiteur, consigne gardée" do
    node = water.map_features.create!(feature_kind: "node", geometry: point,
                                      properties: { "node_type" => "valve", "instructions" => "Trois départs" })
    expect(sheet_at(map_feature_path(node))["choices"]["nodeTypes"]).to include({ "value" => "manifold", "label" => "Répartiteur" })
    patch map_feature_path(node), headers: sheet_format, params: { map_feature: { node_type: "manifold" } }
    expect(node.reload.properties).to include("node_type" => "manifold", "instructions" => "Trois départs")
    expect(node.node_type_label).to eq("Répartiteur")
  end

  it "crée un abreuvoir sur le réseau d'eau" do
    post map_features_path, headers: sheet_format, params: {
      map_feature: { map_layer_id: water.id, feature_kind: "node", geometry: point.to_json, name: "Abreuvoir des chèvres",
                     node_type: "trough" }
    }
    expect(response).to have_http_status(:created)
    node = MapFeature.last
    expect(node.properties).to include("node_type" => "trough")
    expect(node.node_type_label).to eq("Abreuvoir")
  end

  it "refuse un type de nœud d'un autre réseau" do
    post map_features_path, headers: json, params: {
      map_feature: { map_layer_id: water.id, feature_kind: "node", geometry: point.to_json, node_type: "breaker" }
    }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(JSON.parse(response.body)["errors"].join).to include("breaker")
  end

  it "crée un tracé avec son calibre, et le JSON porte réseau, calibre et longueur" do
    post map_features_path, headers: json, params: {
      map_feature: { map_layer_id: water.id, feature_kind: "line", geometry: line.to_json, gauge: "thick" }
    }
    expect(response).to have_http_status(:created)
    props = JSON.parse(response.body)["properties"]
    expect(props).to include("feature_kind" => "line", "network" => "water", "gauge" => "thick", "color" => "#2563EB")
    expect(props["length_m"]).to be_within(1).of(71)

    get map_features_path(format: :json, layer_id: water.id)
    expect(JSON.parse(response.body)["features"].first["properties"]).to include("network" => "water")
  end

  it "affiche la longueur calculée d'un tracé et son calibre dans la fiche" do
    trace = water.map_features.create!(feature_kind: "line", geometry: line, description_i18n: { "fr" => "PE 32" })
    expect(sheet_at(map_feature_path(trace))).to include("featureKind" => "line", "length" => 71, "voiceNotes" => nil)
    expect(sheet["values"]).to include("gauge" => MapFeature::DEFAULT_GAUGE, "description" => "PE 32")
  end

  it "donne la consigne dans la fiche d'un nœud" do
    node = water.map_features.create!(feature_kind: "node", geometry: point,
                                      properties: { "node_type" => "valve", "instructions" => "Quart de tour" })
    expect(sheet_at(map_feature_path(node))).to include("length" => nil)
    expect(sheet["values"]["instructions"]).to eq("Quart de tour")
  end

  describe "origine de l'eau d'un robinet" do
    it "la fiche d'un nœud propose les origines de l'eau, et dit lesquelles ne sont pas potables" do
      tap = water.map_features.create!(feature_kind: "node", geometry: point, properties: { "node_type" => "tap" })
      choices = sheet_at(map_feature_path(tap))["choices"]
      expect(choices["waterSources"].pluck("label")).to include("Eau de pluie", "Captage forestier", "Eau de puits")
      expect(choices["nonPotable"]).to match_array(%w[rain forest_catchment])
    end

    it "enregistre l'origine d'un robinet et la porte dans le JSON" do
      post map_features_path, headers: json, params: {
        map_feature: { map_layer_id: water.id, feature_kind: "node", geometry: point.to_json, name: "Robinet du potager",
                       node_type: "tap", water_source: "rain" }
      }
      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)["properties"]).to include("water_source" => "rain",
                                                                 "water_source_label" => "Eau de pluie",
                                                                 "non_potable" => true)
    end

    it "signale non potables la pluie et le captage forestier, pas le puits, sur la carte" do
      well = water.map_features.create!(feature_kind: "node", geometry: point,
                                        properties: { "node_type" => "tap", "water_source" => "well" })
      rain = water.map_features.create!(feature_kind: "node", geometry: point,
                                        properties: { "node_type" => "tap", "water_source" => "rain" })
      catchment = water.map_features.create!(feature_kind: "node", geometry: point,
                                             properties: { "node_type" => "tap", "water_source" => "forest_catchment" })
      expect(well.as_geojson[:properties]).not_to have_key(:non_potable)
      expect(catchment.as_geojson[:properties]).to include(non_potable: true)
    end

    it "efface l'origine quand le nœud cesse d'être un robinet" do
      tap = water.map_features.create!(feature_kind: "node", geometry: point,
                                       properties: { "node_type" => "tap", "water_source" => "well" })
      patch map_feature_path(tap), headers: sheet_format, params: { map_feature: { node_type: "valve", water_source: "well" } }
      expect(tap.reload.properties).to include("node_type" => "valve")
      expect(tap.properties).not_to have_key("water_source")
    end

    it "refuse une origine inconnue" do
      post map_features_path, headers: json, params: {
        map_feature: { map_layer_id: water.id, feature_kind: "node", geometry: point.to_json,
                       node_type: "tap", water_source: "citerne" }
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["errors"].join).to include("citerne")
    end
  end
end
