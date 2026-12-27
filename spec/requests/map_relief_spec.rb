require "rails_helper"

# Le relief du domaine en 3D et la simulation du ruissellement. Rails ne fait
# que servir des adresses et des fichiers (le MNT en binaire, l'ortho) : tout
# le calcul se joue dans le navigateur.
RSpec.describe "Carte du domaine — relief 3D", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-relief@les4sources.be", password: "password123") }
  let(:root) { Pathname(Dir.mktmpdir("map-terrain")) }
  let(:terrain) { Maps::Terrain.new(root: root) }

  before { allow(Maps::Terrain).to receive(:current).and_return(terrain) }
  after { FileUtils.rm_rf(root) }

  def install_terrain(texture: true, surface: true)
    FileUtils.mkdir_p(root)
    File.binwrite(terrain.grid_path, [0, 100, 200, 300].pack("v*"))
    File.binwrite(terrain.texture_path, "\xFF\xD8fake".b) if texture
    File.binwrite(terrain.surface_path, [500, 600, 700, 800].pack("v*")) if surface
    File.binwrite(terrain.landcover_path, [7, 7, 9, 2].pack("C*")) if surface
    File.write(terrain.metadata_path, {
      cols: 2, rows: 2, west: 545_000.0, north: 6_506_000.0, step: 1.5669, cell_size_m: 1.0,
      z_min: 120.0, z_max: 123.0, z_unit: 0.01, nodata: 65_535, fetched_at: "2026-10-01T00:06:15+02:00",
      surface: (surface ? { z_min: 120.0, z_max: 128.0, z_unit: 0.01, nodata_count: 0 } : nil),
      landcover: (surface ? { nodata: 255, classes: { "7" => "Prairie permanente" } } : nil)
    }.compact.to_json)
  end

  it "exige une session" do
    get map_relief_path

    expect(response).to redirect_to(new_user_session_path)
  end

  context "connecté" do
    before { sign_in user }

    def relief = inertia.props["relief"]

    it "dit que le relief n'est pas installé, sans rien à dessiner" do
      get map_relief_path

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("map_reliefs/show")
      expect(relief).to be_nil
      expect(inertia.props["downloadedOn"]).to be_nil
    end

    it "donne au moteur la grille, l'ortho et les couches à dessiner" do
      install_terrain
      management = MapLayer.for_kind(:management)
      MapLayer.for_kind(:comments)
      plants = MapLayer.for_kind(:plants)

      get map_relief_path

      expect(relief["meta"]).to include("cols" => 2, "rows" => 2, "zMin" => 120.0, "cellSizeM" => 1.0)
      expect(relief["surfaceMeta"]).to eq("zMin" => 120.0, "zUnit" => 0.01)
      %w[grid texture surface landcover].each do |file|
        expect(relief["urls"][file]).to start_with("/map/relief/#{file}?v=")
      end
      expect(relief["layers"].map { |layer| layer["id"] }).to include(management.id)
      expect(relief["layers"].map { |layer| layer["kind"] }).not_to include("comments", "plants")
      expect(relief["plantsLayer"]).to eq(plants.id)
      expect(inertia.props).to include("canEdit" => true, "mapUrl" => "/map", "downloadedOn" => a_string_including("octobre 2026"))
    end

    it "sert la grille en binaire et l'ortho en JPEG, avec un long cache" do
      install_terrain

      get map_relief_grid_path(v: "x")
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/octet-stream")
      expect(response.body.b.unpack("v*")).to eq([0, 100, 200, 300])
      expect(response.headers["Cache-Control"]).to include("immutable")

      get map_relief_texture_path(v: "x")
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/jpeg")

      get map_relief_surface_path(v: "x")
      expect(response).to have_http_status(:ok)
      expect(response.body.b.unpack("v*")).to eq([500, 600, 700, 800])

      get map_relief_landcover_path(v: "x")
      expect(response).to have_http_status(:ok)
      expect(response.body.b.unpack("C*")).to eq([7, 7, 9, 2])
    end

    it "répond 404, sans erreur, quand les fichiers manquent" do
      get map_relief_grid_path
      expect(response).to have_http_status(:not_found)

      install_terrain(texture: false, surface: false)
      get map_relief_texture_path
      expect(response).to have_http_status(:not_found)
      get map_relief_surface_path
      expect(response).to have_http_status(:not_found)
    end

    # Sans modèle de surface, l'écran retire « Végétation » et les arbres en relief.
    it "se passe du modèle de surface quand il manque" do
      install_terrain(surface: false)

      get map_relief_path

      expect(relief["urls"]).to include("surface" => nil, "landcover" => nil)
      expect(relief["surfaceMeta"]).to eq({})
    end

    it "se rejoint depuis la carte et depuis la barre des pages annexes" do
      get map_carnet_path
      expect(subnav_links(:map).pluck("path")).to include(map_relief_path)
    end
  end
end
