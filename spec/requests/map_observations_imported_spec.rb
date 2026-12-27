require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Un relevé importé d'observations.be : sa fiche dit d'où il vient, qui l'a
# observé, et renvoie à la fiche d'origine.
RSpec.describe "Carte du domaine — relevé importé d'observations.be", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers

  let(:user) { User.create!(email: "agent-obs@les4sources.be", password: "password123") }
  let(:layer) { MapLayer.for_kind(:biodiversity) }
  let!(:record) do
    layer.map_features.create!(
      feature_kind: "observation", geometry: { "type" => "Point", "coordinates" => [4.90769, 50.341339] },
      properties: { "realm" => "fungi", "species_common" => "Lépiote élevée", "species_latin" => "Macrolepiota procera",
                    "observed_on" => "2023-09-30", "count" => 12, "source" => "observations.be", "source_id" => "289302713",
                    "source_url" => "https://observations.be/observation/289302713/", "observer_name" => "François Hela",
                    "photos_count" => 2,
                    "photo_urls" => ["https://observations.be/media/photo/78263003.jpg",
                                     "https://observations.be/media/photo/78263004.jpg"] }
    )
  end

  before { sign_in user }

  it "montre la source, l'observateur externe et le lien vers la fiche d'origine" do
    sheet_at(map_feature_path(record))

    expect(sheet["imported"]).to eq("observer" => "François Hela", "photosCount" => 2,
                                    "url" => "https://observations.be/observation/289302713/")
    # L'observateur vient de là-bas : personne à choisir ici.
    expect(sheet["observers"]).to be_empty
    expect(sheet["values"]["realm"]).to eq("fungi")
  end

  it "montre les photos d'observations.be depuis leur adresse d'origine, à part des nôtres" do
    record.photos.attach(Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/capture.png"), "image/png"))

    sheet_at(map_feature_path(record))

    expect(sheet["remotePhotos"].pluck("url")).to eq(["https://observations.be/media/photo/78263003.jpg",
                                                      "https://observations.be/media/photo/78263004.jpg"])
    expect(sheet["photos"].sole["removeUrl"]).to be_present
    expect(sheet["remotePhotos"].pluck("removeUrl")).to all(be_nil)
  end

  it "ignore une adresse de photo qui n'est pas https" do
    record.update!(properties: record.properties.merge("photo_urls" => ["javascript:alert(1)"]))

    expect(sheet_at(map_feature_path(record))["remotePhotos"]).to be_empty
  end

  it "refuse un lien de source qui n'est pas une adresse web" do
    record.properties = record.properties.merge("source_url" => "javascript:alert(1)")

    expect(record).not_to be_valid
    expect(record.errors.full_messages.join).to include("adresse web")
  end
end
