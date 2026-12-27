require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# La couche « Bio-indicatrices » : relevé photo créé d'un geste (rien en base
# avant « Enregistrer »), statut « À analyser », fiche analysée, liste filtrée,
# et l'analyse écrite par l'API agent.
RSpec.describe "Carte du domaine — plantes bio-indicatrices", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:bob) { User.create!(email: "bob-bioind@les4sources.be", password: "password123") }
  let(:layer) { MapLayer.for_kind(:bioindicators) }
  let(:photo) { Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/capture.png"), "image/png") }
  let(:renoncule) do
    BioindicatorSpecies.create!(latin_name: "Ranunculus repens", name: "Renoncule rampante", agronomy: "degrading",
                                indicator_traits: "Sols engorgés l'hiver, tassés.", biotope_primary: "Bords des eaux.",
                                indicators: [{ key: "waterlogging", strength: 3 }])
  end

  def analyzed!
    layer.map_features.create!(
      feature_kind: "bioindicator", created_by: bob, geometry: { "type" => "Point", "coordinates" => [4.9078, 50.3414] },
      properties: { "status" => "analyzed", "observed_on" => "2026-10-01",
                    "analysis" => { "summary" => "Sol frais, tassé, à engorgement hivernal.", "agronomy" => "degrading",
                                    "indicators" => [{ "key" => "waterlogging", "strength" => 2 }],
                                    "advice" => "Limiter le piétinement en hiver.",
                                    "species" => [{ "species_id" => renoncule.id, "name" => "Renoncule rampante",
                                                    "latin_name" => "Ranunculus repens", "confidence" => "high",
                                                    "abundance" => "frequent", "note" => "Feuilles à segment médian pétiolé." }] } }
    )
  end

  context "connecté" do
    before { sign_in bob }

    it "crée la couche en ouvrant la carte, avec sa fiche de relevé et sa liste" do
      MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                           bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
      expect { get map_path }.to change { MapLayer.where(kind: "bioindicators").count }.from(0).to(1)
      expect(inertia.props[:map]["layers"]).to include(a_hash_including("kind" => "bioindicators", "name" => "Bio-indicatrices"))
      expect(inertia.props[:map]["urls"]["newBioindicator"]).to eq(new_map_bioindicator_path)
      expect(inertia.props[:map]["urls"]["bioindicators"]).to eq(map_bioindicators_path)
    end

    it "sert la fiche d'un relevé pas encore créé : photos JPEG ou PNG, date du jour" do
      travel_to Time.zone.local(2026, 10, 2, 10) do
        expect { sheet_at(new_map_bioindicator_path(lat: 50.3414, lng: 4.9078)) }.not_to(change { MapFeature.count })
        expect(sheet).to include("kind" => "bioindicator", "id" => nil, "url" => map_bioindicators_path, "accept" => "image/jpeg,image/png",
                                 "today" => "2026-10-02", "point" => { "lat" => 50.3414, "lng" => 4.9078 })
      end
    end

    it "crée le point avec ses photos et ses notes, « À analyser »" do
      expect do
        post map_bioindicators_path, headers: sheet_format, params: {
          lat: 50.3414, lng: 4.9078, bioindicator: { description: "Bas de pente, sol piétiné", photos: [photo] }
        }
      end.to change { MapFeature.bioindicators.count }.by(1)

      feature = MapFeature.bioindicators.last
      expect(feature.properties).to include("status" => "to_analyze", "observer_id" => bob.id)
      expect(feature.description_i18n["fr"]).to eq("Bas de pente, sol piétiné")
      expect(feature.photos.size).to eq(1)
      expect(feature.geometry["coordinates"]).to eq([4.9078, 50.3414])
      expect(sheet_event).to eq("type" => "saved", "id" => feature.id, "layerId" => layer.id.to_s)
      expect(sheet["status"]).to include("pending" => true, "label" => "À analyser", "requestUrl" => nil)
      expect(sheet["photos"].size).to eq(1)
    end

    it "refuse un relevé sans photo" do
      expect do
        post map_bioindicators_path, headers: sheet_format, params: { lat: 50.3414, lng: 4.9078, bioindicator: { description: "Rien" } }
      end.not_to(change { MapFeature.count })
      expect(response).to have_http_status(:unprocessable_content)
      expect(sheet_errors).to eq("Ajoute au moins une photo des plantes.")
    end

    it "montre l'analyse : diagnostic, indicateurs, pistes, espèces et leur fiche" do
      feature = analyzed!
      sheet_at(map_feature_path(feature))

      expect(sheet["status"]).to include("pending" => false, "label" => "Sol en cours de dégradation",
                                         "requestUrl" => request_analysis_map_bioindicator_path(feature))
      analysis = sheet["analysis"]
      expect(analysis).to include("summary" => "Sol frais, tassé, à engorgement hivernal.", "advice" => "Limiter le piétinement en hiver.")
      expect(analysis["indicators"].sole).to include("label" => "Engorgement, hydromorphie", "strength" => 2)
      species = analysis["species"].sole
      expect(species).to include("name" => "Renoncule rampante", "latinName" => "Ranunculus repens",
                                 "detail" => "Fréquente · identification sûre")
      expect(species["facts"].pluck("value")).to include("Sols engorgés l'hiver, tassés.", "Bords des eaux.")
    end

    it "redemande une analyse" do
      feature = analyzed!
      post request_analysis_map_bioindicator_path(feature), headers: sheet_format

      expect(feature.reload.bioindicator_status).to eq("to_analyze")
      expect(sheet["status"]).to include("label" => "À analyser", "detail" => "Nouvelle analyse demandée ; la précédente reste ci-dessous.")
    end

    it "filtre la liste par statut et par indicateur" do
      analyzed!
      layer.map_features.create!(feature_kind: "bioindicator", created_by: bob,
                                 geometry: { "type" => "Point", "coordinates" => [4.908, 50.341] })

      list = map_data_at(map_bioindicators_path)
      expect(list).to include("total" => 2, "toAnalyze" => 1, "ids" => nil, "filtered" => false)
      expect(list["rows"].size).to eq(2)

      list = map_data_at(map_bioindicators_path(indicator: "waterlogging"))
      expect(list["rows"].sole).to include("title" => a_string_including("Renoncule rampante"), "indicators" => "Engorgement, hydromorphie")

      # La carte ne montre que les relevés retenus par le filtre.
      list = map_data_at(map_bioindicators_path(status: "to_analyze"))
      expect(list["ids"]).to eq([list["rows"].sole["id"]])
    end
  end

  describe "par l'API agent" do
    let(:token) { "test-token-bioind" }
    let(:auth) { { "Authorization" => "Bearer #{token}" } }

    around do |example|
      previous = ENV["AGENT_API_TOKEN"]
      ENV["AGENT_API_TOKEN"] = token
      example.run
      ENV["AGENT_API_TOKEN"] = previous
    end

    it "crée ou complète une fiche espèce (upsert sur le nom latin)" do
      body = { bioindicator_species: { latin_name: "Plantago lanceolata", name: "Plantain lancéolé", agronomy: "balanced",
                                       indicators: [{ key: "biological_activity", strength: 2 }] } }
      post "/api/v1/bioindicator_species", params: body, headers: auth, as: :json
      expect(response).to have_http_status(:created)
      id = JSON.parse(response.body).dig("data", "id")

      post "/api/v1/bioindicator_species", params: { bioindicator_species: { latin_name: "plantago LANCEOLATA", ecology: "preserved" } },
                                           headers: auth, as: :json
      expect(response).to have_http_status(:ok)
      data = JSON.parse(response.body)["data"]
      expect(data).to include("id" => id, "name" => "Plantain lancéolé", "ecology" => "preserved",
                              "indicators" => [{ "key" => "biological_activity", "strength" => 2 }])

      get "/api/v1/bioindicator_species", params: { latin_name: "Plantago lanceolata" }, headers: auth
      expect(JSON.parse(response.body)["data"].map { |sheet| sheet["id"] }).to eq([id])
    end

    it "liste les relevés à analyser avec leurs photos, puis y écrit l'analyse" do
      feature = layer.map_features.create!(feature_kind: "bioindicator", geometry: { "type" => "Point", "coordinates" => [4.9078, 50.3414] })
      feature.photos.attach(photo)

      get "/api/v1/map_features", params: { layer_kind: "bioindicators", kind: "bioindicator" }, headers: auth
      listed = JSON.parse(response.body)["data"].first
      expect(listed["properties"]).to include("status" => "to_analyze")

      get "/api/v1/map_features/#{feature.id}", headers: auth
      expect(JSON.parse(response.body).dig("data", "photos").first["url"]).to be_present

      properties = listed["properties"].merge(
        "status" => "analyzed",
        "analysis" => { "summary" => "Sol frais, tassé.", "agronomy" => "degrading",
                        "indicators" => [{ "key" => "compaction", "strength" => 2 }],
                        "species" => [{ "species_id" => renoncule.id, "name" => "Renoncule rampante", "confidence" => "high" }] }
      )
      patch "/api/v1/map_features/#{feature.id}", params: { map_feature: { properties: properties } }, headers: auth, as: :json
      expect(response).to have_http_status(:ok)
      expect(feature.reload.analysis_agronomy).to eq("degrading")
      expect(feature.bioindicator_status).to eq("analyzed")

      patch "/api/v1/map_features/#{feature.id}", params: { map_feature: { properties: properties.merge("analysis" => { "summary" => "" }) } },
                                                  headers: auth, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
