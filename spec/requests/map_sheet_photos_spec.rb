require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Toute fiche de la carte donne ses photos, chacune en vignette et en grand, avec
# de quoi la retirer : objets de toutes les couches, relevés de bio-indicatrices,
# plantes nourricières. Le relevé de biodiversité ajoute celles d'observations.be
# (`map_observations_imported_spec`).
RSpec.describe "Carte du domaine — photos d'une fiche", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers

  let(:user) { User.create!(email: "agent-carousel@les4sources.be", password: "password123") }
  let(:point) { { "type" => "Point", "coordinates" => [4.9078, 50.3414] } }

  before { sign_in user }

  def attach_photos(record, count)
    count.times do
      record.photos.attach(Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/capture.png"), "image/png"))
    end
  end

  def expect_photos(path, count)
    photos = sheet_at(path)["photos"]
    expect(photos.size).to eq(count)
    expect(photos.map(&:keys)).to all(match_array(%w[id url thumbUrl alt removeUrl]))
    expect(photos.flat_map(&:values)).to all(be_present)
  end

  it "un objet de la couche Gestion" do
    feature = MapLayer.for_kind(:management).map_features.create!(feature_kind: "point", geometry: point)
    expect_photos(map_feature_path(feature), 0)

    attach_photos(feature, 2)
    expect_photos(map_feature_path(feature), 2)
  end

  it "un relevé de bio-indicatrices" do
    record = MapLayer.for_kind(:bioindicators).map_features.create!(feature_kind: "bioindicator", geometry: point)
    attach_photos(record, 3)
    expect_photos(map_feature_path(record), 3)
  end

  it "une plante nourricière" do
    plant = Plant.create!(name: "Pommier du haut", number: 7)
    expect_photos(plant_path(plant), 0)

    attach_photos(plant, 2)
    expect_photos(plant_path(plant), 2)
  end
end
