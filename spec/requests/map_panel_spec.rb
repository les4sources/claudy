require "rails_helper"

# Le panneau de la carte (Michael, 2026-10-03), écrit en React
# (`components/map/shell/Panel`, testé avec Vitest) : ce que Rails lui donne.
RSpec.describe "Carte du domaine — panneau", type: :request do
  include Devise::Test::IntegrationHelpers

  before do
    sign_in User.create!(email: "agent-panneau@les4sources.be", password: "password123")
    MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                         bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
  end

  # Michael, 2026-12-17 : la vue par défaut est celle des réseaux techniques.
  it "met les réseaux en tête, dans l'ordre eau, électricité, gaz, ethernet, puis les autres couches" do
    # Les couches réseau créées dans le désordre gardent l'ordre du panneau.
    %w[ethernet gas].each do |network|
      MapLayer.create!(kind: "network", name: MapLayer::NETWORKS.dig(network, :name), settings: { "network" => network })
    end
    get map_path

    layers = inertia.props[:map]["layers"]
    expect(layers.first(4).pluck("network")).to eq(%w[water electric gas ethernet])
    expect(layers.drop(4).pluck("kind")).to match_array(%w[venues management welcome plants comments biodiversity bioindicators])
  end

  it "range les pages annexes en pied, dans l'ordre" do
    get map_path

    expect(inertia.props[:pages].map { |page| page.values_at("label", "href") }.first(6)).to eq([
      ["Carnet", map_carnet_path], ["Récoltes", map_recoltes_path], ["Plantes", map_plantes_path],
      ["Espèces", map_especes_path], ["Biodiversité", map_biodiversite_path], ["Relief 3D", map_relief_path]
    ])
  end
end
