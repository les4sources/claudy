require "rails_helper"

# Carte du domaine en nouvelle interface. Du 2026-10-24 au 2026-12-22, la v2
# montrait la carte Terranova en iframe et gardait la carte interne pour
# l'ancienne interface. L'ancienne coupée, /map ouvre la carte de Claudy dans
# la coquille v2, et Terranova reste à un clic.
RSpec.describe "Carte du domaine en nouvelle interface", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "carte-v2@les4sources.be", password: "password123") }

  before { sign_in user }

  it "ouvre la carte interne dans la coquille v2, avec Terranova en lien" do
    MapBaseLayer.create!(key: "test-layer", name: "Couche de test", captured_on: Date.new(2023, 5, 1), min_zoom: 12, max_zoom: 20,
                         bounds: { "south" => 50.3392832, "west" => 4.9031066, "north" => 50.3435344, "east" => 4.9126003 })

    get "/map"

    expect(response).to have_http_status(:ok)
    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css("iframe.ui-tn-frame")).to be_nil
    expect(doc.at_css("[data-controller~='map']")).to be_present
    expect(doc.at_css("body")["class"]).to include("ui-v2-map")
    terranova = doc.at_css("a[data-map-terranova-link]")
    expect(terranova["href"]).to start_with("https://terranova.semisto.org/p/les-4-sources")
    expect(terranova["target"]).to eq("_blank")
  end
end
