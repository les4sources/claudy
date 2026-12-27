require "rails_helper"

# Epic #348, phase 7 — le calendrier des récoltes (`GET /map/recoltes`) : douze
# mois, les plantes qui s'y récoltent avec la partie, regroupées par espèce,
# filtres partie et zone, plantes mortes écartées, liens vers la carte.
RSpec.describe "Carte du domaine — calendrier des récoltes (epic #348, phase 7)", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "agent-recoltes@les4sources.be", password: "password123") }
  let(:apple) { PlantSpecies.create!(name: "Pommier") }
  let(:elder) { PlantSpecies.create!(name: "Sureau") }
  let(:html) { Nokogiri::HTML(response.body) }

  def month(number) = inertia.props[:months][number - 1]
  def group(number, key) = month(number)["groups"].find { |group| group["key"] == key }
  def names(number) = month(number)["groups"].flat_map { |group| group["plants"].map { |plant| plant["name"] } }

  before do
    apple.harvest_windows.create!(part: "fruit", months: [9, 10])
    elder.harvest_windows.create!(part: "flower", months: [6])
    elder.harvest_windows.create!(part: "fruit", months: [9])
  end

  let!(:reinette) { Plant.create!(name: "Pommier Reinette Hernaut", number: 4, plant_species: apple, zone: "Verger") }
  let!(:boskoop) { Plant.create!(name: "Pommier Boskoop", number: 2, plant_species: apple, zone: "Verger") }
  let!(:elderberry) { Plant.create!(name: "Sureau de la mare", plant_species: elder, zone: "Mare") }

  it "exige une session Devise" do
    get map_recoltes_path
    expect(response).to have_http_status(:unauthorized).or redirect_to(new_user_session_path)
  end

  context "connecté" do
    before { sign_in user }

    it "rend douze mois et repère celui qui court" do
      travel_to(Date.new(2026, 9, 15)) { get map_recoltes_path }

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("harvest_calendar/index")
      expect(inertia.props[:months].size).to eq(12)
      expect(inertia.props[:currentMonth]).to eq(9)
      expect(month(9)["name"]).to eq("Septembre")
      expect(html.at_css("#subnav-map a[aria-current='page']").text).to eq("Récoltes")
    end

    it "regroupe les individus d'une espèce et compte les plantes du mois" do
      get map_recoltes_path

      expect(month(9)["count"]).to eq(3)
      apples = group(9, "species-#{apple.id}-fruit")
      expect(apples).to include("title" => "Pommier", "part" => "fruit")
      # Dans l'ordre des numéros.
      expect(apples["plants"].map { |plant| plant["name"] }).to eq(["Pommier Boskoop", "Pommier Reinette Hernaut"])

      expect(group(6, "species-#{elder.id}-flower")["title"]).to eq("Sureau de la mare")
      expect(names(6)).to eq(["Sureau de la mare"])
      expect(month(1)).to include("count" => 0, "groups" => [])
    end

    it "suit le calendrier propre d'une plante plutôt que celui de son espèce" do
      reinette.harvest_windows.create!(part: "fruit", months: [8])
      get map_recoltes_path

      expect(names(8)).to eq(["Pommier Reinette Hernaut"])
      expect(names(9)).not_to include("Pommier Reinette Hernaut")
    end

    it "écarte les plantes mortes" do
      boskoop.update!(status: "dead")
      get map_recoltes_path
      expect(names(9)).not_to include("Pommier Boskoop")
    end

    it "filtre par partie et par zone" do
      get map_recoltes_path(part: "flower")
      expect(names(9)).to be_empty
      expect(names(6)).to eq(["Sureau de la mare"])
      expect(inertia.props[:parts].find { |part| part["current"] }["label"]).to eq("Fleur")

      get map_recoltes_path(zone: "Mare")
      expect(names(9)).to eq(["Sureau de la mare"])
    end

    it "mène à la plante sur la carte si elle est placée, à sa fiche sinon" do
      elderberry.place!(latitude: 50.34, longitude: 4.905)
      get map_recoltes_path

      expect(group(6, "species-#{elder.id}-flower")["plants"].first).to include("url" => map_path(feature: elderberry.map_feature_id), "placed" => true)
      waiting = group(9, "species-#{apple.id}-fruit")["plants"].first
      expect(waiting).to include("url" => map_path(plant: boskoop.id), "placed" => false)
    end

    it "a son entrée dans le panneau de la carte" do
      MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                           bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
      get map_path
      expect(inertia.props[:pages]).to include({ "label" => "Récoltes", "href" => map_recoltes_path })
    end
  end
end
