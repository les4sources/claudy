require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# La carte en lecture seule (rôle Kid, Michael 2026-10-12) : Kid consulte la
# carte et ses fiches, sans aucun geste d'écriture proposé.
RSpec.describe "Carte du domaine — lecture seule", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers

  let(:html) { Nokogiri::HTML(response.body) }
  let(:apple) { PlantSpecies.create!(name: "Pommier", latin_name: "Malus domestica") }
  let(:plant) { Plant.create!(name: "Pommier du haut", number: 42, plant_species: apple).tap { |p| p.place!(latitude: 50.34, longitude: 4.905) } }

  before do
    MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                         bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
    MapLayer.for_kind(:plants)
    MapLayer.for_kind(:comments)
  end

  context "Kid" do
    before { sign_in User.create!(email: "kid@les4sources.be", password: "password123", access_roles: %w[kid]) }

    it "ouvre la carte en lecture seule, sans pose au toucher ni création de plante" do
      get map_path
      expect(response).to have_http_status(:ok)
      expect(html.at_css("body")["class"].to_s.split).to include("map-read-only")
      expect(inertia.props[:map]["readOnly"]).to be(true)
      expect(inertia.props[:map]["urls"].slice("newComment", "newObservation", "newBioindicator").values).to all(be_nil)
    end

    it "lit la fiche d'une plante, sans pouvoir la modifier" do
      expect(sheet_at(plant_path(plant))).to include("canEdit" => false, "title" => "Pommier du haut")
      expect { patch plant_path(plant), headers: sheet_format, params: { plant: { name: "Autre" } } }.not_to(change { plant.reload.name })
    end
  end

  context "Sourcier" do
    before { sign_in User.create!(email: "michael@les4sources.be", password: "password123") }

    it "garde tous les gestes d'écriture" do
      get map_path
      expect(html.at_css("body")["class"].to_s.split).not_to include("map-read-only")
      expect(inertia.props[:map]["readOnly"]).to be(false)
      expect(inertia.props[:map]["urls"]["newComment"]).to be_present

      expect(sheet_at(plant_path(plant))["canEdit"]).to be(true)
    end
  end
end
