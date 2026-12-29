require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# La carte en lecture seule (rôle Kid, Michael 2026-10-12) : Kid consulte la
# carte et ses fiches, sans aucun geste d'écriture proposé.
RSpec.describe "Carte du domaine — lecture seule", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers

  let(:zone) do
    MapLayer.for_kind(:management).map_features.create!(feature_kind: "point", name_i18n: { "fr" => "La mare" },
                                                        geometry: { "type" => "Point", "coordinates" => [4.905, 50.34] })
  end

  before do
    MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                         bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
    MapLayer.for_kind(:comments)
  end

  context "Kid" do
    before { sign_in User.create!(email: "kid@les4sources.be", password: "password123", access_roles: %w[kid]) }

    it "ouvre la carte en lecture seule, sans pose au toucher" do
      get map_path
      expect(response).to have_http_status(:ok)
      expect(inertia.props[:map]["readOnly"]).to be(true)
      expect(inertia.props[:map]["urls"].slice("newComment", "newObservation").values).to all(be_nil)
    end

    it "lit la fiche d'un objet, sans pouvoir le modifier" do
      expect(sheet_at(map_feature_path(zone))).to include("canEdit" => false, "title" => "La mare")
      expect { patch map_feature_path(zone), headers: sheet_format, params: { map_feature: { name: "Autre" } } }.not_to(change { zone.reload.name(:fr) })
    end
  end

  context "Sourcier" do
    before { sign_in User.create!(email: "michael@les4sources.be", password: "password123") }

    it "garde tous les gestes d'écriture" do
      get map_path
      expect(inertia.props[:map]["readOnly"]).to be(false)
      expect(inertia.props[:map]["urls"]["newComment"]).to be_present

      expect(sheet_at(map_feature_path(zone))["canEdit"]).to be(true)
    end
  end
end
