require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Epic #348, phase 7 — le mode Placement : la liste des plantes à placer
# (`GET /map/plants/unplaced`, filtres zone et recherche) et la pose ou le
# déplacement d'un point (`POST /map/plants/:id/place`).
RSpec.describe "Carte du domaine — placer les plantes (epic #348, phase 7)", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers

  let(:user) { User.create!(email: "agent-placement@les4sources.be", password: "password123") }
  let(:json) { { "Accept" => "application/json" } }
  let(:apple) { PlantSpecies.create!(name: "Pommier", latin_name: "Malus domestica") }
  let(:pear) { PlantSpecies.create!(name: "Poirier") }
  let!(:reinette) { Plant.create!(name: "Pommier Reinette Hernaut", number: 3, plant_species: apple, zone: "Verger", status: "to_place") }
  let!(:conference) { Plant.create!(name: "Poirier Conférence", number: 1, plant_species: pear, zone: "Verger", status: "to_place") }
  let!(:medlar) { Plant.create!(name: "Néflier", number: 2, zone: "Potager", status: "to_place") }

  it "exige une session Devise" do
    get unplaced_plants_path
    expect(response).to have_http_status(:unauthorized).or redirect_to(new_user_session_path)
  end

  context "connecté" do
    before { sign_in user }

    describe "la liste des plantes à placer" do
      it "est triée par numéro, sans les plantes placées ni mortes" do
        Plant.create!(name: "Pommier mort", status: "dead")
        Plant.create!(name: "Cognassier placé").place!(latitude: 50.34, longitude: 4.905)

        list = map_data_at(unplaced_plants_path)

        expect(list["total"]).to eq(3)
        expect(list["rows"].pluck("name")).to eq(["Poirier Conférence", "Néflier", "Pommier Reinette Hernaut"])
        expect(list["rows"].first).to include("id" => conference.id, "number" => "1", "detail" => "Poirier · Verger")
        expect(list["zones"].pluck("value")).to eq(%w[Potager Verger])
      end

      it "filtre par zone" do
        list = map_data_at(unplaced_plants_path(zone: "Potager"))
        expect(list["rows"].pluck("name")).to eq(["Néflier"])
        expect(list["total"]).to eq(3)
      end

      it "filtre par recherche (nom d'espèce ou numéro)" do
        expect(map_data_at(unplaced_plants_path(q: "pommier"))["rows"].pluck("name")).to eq(["Pommier Reinette Hernaut"])
        expect(map_data_at(unplaced_plants_path(q: "#2"))["rows"].pluck("name")).to eq(["Néflier"])
      end

      it "est vide quand tout est placé" do
        Plant.to_place.find_each { |plant| plant.place!(latitude: 50.34, longitude: 4.905) }
        expect(map_data_at(unplaced_plants_path)).to include("rows" => [], "total" => 0)
      end
    end

    describe "la carte" do
      before do
        MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                             bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
      end

      it "reçoit le nombre de plantes à placer, la plante à montrer et l'adresse du placement" do
        get map_path(plant: medlar.id)

        expect(inertia.props[:map]).to include("unplaced" => 3, "focusPlant" => medlar.id)
        expect(inertia.props[:map]["urls"]["place"]).to eq("/map/plants/__ID__/place")
      end

      it "se centre sur le point d'une plante déjà placée" do
        reinette.place!(latitude: 50.34, longitude: 4.905)
        get map_path(plant: reinette.id)
        expect(inertia.props[:map]).to include("focusFeature" => reinette.map_feature_id, "focusPlant" => nil)
      end

      it "ignore une plante inconnue dans l'URL" do
        get map_path(plant: "999999")
        expect(inertia.props[:map]["focusPlant"]).to be_nil
      end
    end

    describe "la pose d'un point" do
      it "crée le point dans la couche Plantes et passe la plante « à placer » à « existante »" do
        expect do
          post place_plant_path(reinette), headers: json, params: { latitude: "50,3412", longitude: "4.9051" }
        end.to change(MapFeature, :count).by(1)

        expect(response).to have_http_status(:ok)
        reinette.reload
        feature = reinette.map_feature
        expect(feature).to have_attributes(feature_kind: "plant", map_layer: MapLayer.for_kind(:plants), name: "Pommier Reinette Hernaut")
        expect(feature.geometry).to eq("type" => "Point", "coordinates" => [4.9051, 50.3412])
        expect(feature.created_by).to eq(user)
        expect(reinette.status).to eq("existing")

        data = JSON.parse(response.body)
        expect(data).to include("plant_id" => reinette.id, "map_feature_id" => feature.id, "layer_id" => feature.map_layer_id,
                                "moved" => false, "remaining" => 2, "latitude" => 50.3412, "longitude" => 4.9051)
      end

      it "déplace le point d'une plante déjà placée, sans en créer un second" do
        reinette.place!(latitude: 50.34, longitude: 4.905)
        feature_id = reinette.map_feature_id

        expect do
          post place_plant_path(reinette), headers: json, params: { latitude: 50.3401, longitude: 4.9062 }
        end.not_to change(MapFeature, :count)

        expect(JSON.parse(response.body)).to include("moved" => true, "map_feature_id" => feature_id)
        expect(reinette.reload.map_feature.geometry["coordinates"]).to eq([4.9062, 50.3401])
      end

      it "garde un statut métier autre que « à placer »" do
        medlar.update!(status: "planted")
        post place_plant_path(medlar), headers: json, params: { latitude: 50.34, longitude: 4.905 }
        expect(medlar.reload.status).to eq("planted")
      end

      it "refuse des coordonnées illisibles ou hors du globe (422), sans rien écrire" do
        [{ latitude: "abc", longitude: "4.9" }, { latitude: "50.3" }, { latitude: "95", longitude: "4.9" },
         { latitude: "50.3", longitude: "Infinity" }].each do |params|
          expect do
            post place_plant_path(reinette), headers: json, params: params
          end.not_to change(MapFeature, :count)
          expect(response).to have_http_status(:unprocessable_content)
          expect(JSON.parse(response.body)["error"]).to include("Position illisible")
        end
        expect(reinette.reload.status).to eq("to_place")
      end

      it "« Annuler » en JSON rend la plante à la liste" do
        post place_plant_path(reinette), headers: json, params: { latitude: 50.34, longitude: 4.905 }
        post unplace_plant_path(reinette), headers: json

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to include("remaining" => 3, "map_feature_id" => nil, "status" => "to_place")
        expect(reinette.reload.map_feature).to be_nil
      end
    end
  end
end
