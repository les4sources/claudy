require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# « Nouvelle plante » : un spécimen qu'on vient de mettre en terre, parfois
# d'une espèce que la base ne connaît pas encore. La fiche vide s'ouvre dans le
# panneau de la carte, l'espèce se crée par son nom, et la plante naît sans
# point — prête à être posée.
RSpec.describe "Carte du domaine — nouvelle plante", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers

  let(:user) { User.create!(email: "agent-nouvelle-plante@les4sources.be", password: "password123") }

  it "exige une session Devise" do
    get new_plant_path
    expect(response).to have_http_status(:unauthorized).or redirect_to(new_user_session_path)
  end

  context "connecté" do
    before { sign_in user }

    it "ouvre une fiche vide, plantée aujourd'hui dans la zone filtrée" do
      sheet_at(new_plant_path(zone: "Verger"))

      expect(sheet).to include("kind" => "plant", "id" => nil, "title" => "Nouvelle plante", "url" => plants_path)
      expect(sheet["values"]).to include("plantedOn" => Date.current.iso8601, "zone" => "Verger", "status" => "planted")
      # Rien à récolter, noter ou placer avant d'exister.
      expect(sheet.values_at("harvest", "notes", "tasks", "placement")).to all(be_nil)
    end

    it "crée la plante avec ses photos, envoyées ensemble" do
      png = fixture_file_upload(Rails.root.join("spec/fixtures/files/map-tiles/test-layer/rgb/12/2103/1383.png"), "image/png")
      post plants_path, headers: sheet_format, params: { plant: { species_name: "Kaki", status: "planted", photos: [png, png, png] } }

      expect(response).to have_http_status(:created)
      expect(Plant.last.photos.count).to eq(3)
    end

    it "crée la plante et son espèce inconnue par leur nom, sans point sur la carte" do
      expect do
        post plants_path, headers: sheet_format, params: {
          plant: { name: "", species_name: "  Kaki  ", variety_name: "Fuyu", zone: "Verger", number: "#97",
                   status: "planted", planted_on: "2026-09-28" }
        }
      end.to change(Plant, :count).by(1).and change(PlantSpecies, :count).by(1)

      expect(response).to have_http_status(:created)
      plant = Plant.last
      expect(plant.plant_species.name).to eq("Kaki")
      expect(plant.plant_variety.name).to eq("Fuyu")
      expect(plant.name).to be_present
      expect(plant).to have_attributes(number: 97, zone: "Verger", status: "planted", created_by: user,
                                       planted_on: Date.new(2026, 9, 28), planted_year: 2026, map_feature_id: nil)
      expect(Plant.alive.to_place).to include(plant)

      expect(sheet).to include("id" => plant.id, "url" => plant_path(plant))
      expect(sheet["placement"]).to include("placed" => false, "dead" => false)
      expect(sheet_event).to eq("type" => "created")
      expect(sheet_notice).to start_with("Plante créée.")
    end

    it "réutilise une espèce existante sans la dupliquer (casse et accents indifférents)" do
      PlantSpecies.create!(name: "Néflier")

      expect do
        post plants_path, headers: sheet_format, params: { plant: { species_name: "néflier", status: "planted" } }
      end.to change(Plant, :count).by(1).and change(PlantSpecies, :count).by(0)
    end

    it "refuse une plante sans nom ni espèce" do
      expect do
        post plants_path, headers: sheet_format, params: { plant: { name: "", species_name: "", status: "planted" } }
      end.not_to change(Plant, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(sheet_errors).to include("Nom doit être rempli")
    end

    it "annule l'espèce créée quand la plante est refusée" do
      expect do
        post plants_path, headers: sheet_format, params: { plant: { species_name: "Goji", number: "-3", status: "planted" } }
      end.not_to change(PlantSpecies, :count)

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "la carte ouvre la fiche vide depuis `/map?plant=new`, et la liste y renvoie" do
      MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                           bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
      get map_path(plant: "new")
      expect(inertia.props[:map]).to include("openNewPlant" => true, "focusPlant" => nil)
      expect(inertia.props[:map]["urls"]["newPlant"]).to eq(new_plant_path)

      get map_path
      expect(inertia.props[:map]["openNewPlant"]).to be(false)

      get map_plantes_path
      expect(inertia.props[:urls]["new"]).to eq(map_path(plant: "new"))
    end
  end
end
