require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Toute fiche de la carte donne ses photos, chacune en vignette et en grand, avec
# de quoi la retirer : objets de toutes les couches. Le relevé de biodiversité ajoute celles d'observations.be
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
    expect(photos.map(&:keys)).to all(match_array(%w[id url thumbUrl video alt removeUrl]))
    expect(photos.pluck("video")).to all(be(false))
    expect(photos.flat_map { |photo| photo.except("video").values }).to all(be_present)
  end

  it "un objet de la couche Gestion" do
    feature = MapLayer.for_kind(:management).map_features.create!(feature_kind: "point", geometry: point)
    expect_photos(map_feature_path(feature), 0)

    attach_photos(feature, 2)
    expect_photos(map_feature_path(feature), 2)
  end

  describe "les vidéos (Michael, 2026-12-29)" do
    let(:feature) { MapLayer.for_kind(:management).map_features.create!(feature_kind: "point", geometry: point) }
    # L'en-tête d'un vrai MP4 : le serveur relit la nature du fichier.
    let(:bytes) { "\x00\x00\x00\x18ftypmp42\x00\x00\x00\x00mp42isom".b + ("0123456789" * 10).b }

    def attach_video(filename: "vanne.mov", content_type: "video/quicktime")
      feature.photos.attach(io: StringIO.new(bytes), filename: filename, content_type: content_type, identify: false)
      feature.photos.last
    end

    it "se joignent par le même bouton et se lisent dans la page" do
      blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(bytes), filename: "vanne.mp4", content_type: "video/mp4", identify: false)
      patch map_feature_path(feature), headers: sheet_format, params: { map_feature: { photos: [blob.signed_id] } }
      expect(response).to have_http_status(:ok)
      expect(sheet["accept"]).to include("image/jpeg", "video/mp4", "video/quicktime")
      video = sheet["photos"].sole
      expect(video).to include("video" => true, "thumbUrl" => nil, "url" => video_map_feature_path(feature, photo_id: feature.reload.photos.last.id))

      get video["url"]
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("video/mp4")
      expect(response.headers["Content-Disposition"]).to start_with("inline")
      expect(response.body).to eq(bytes)
    end

    it "se servent par morceaux, comme Safari le demande" do
      get video_map_feature_path(feature, photo_id: attach_video.id), headers: { "Range" => "bytes=24-33" }
      expect(response).to have_http_status(:partial_content)
      expect(response.headers["Content-Range"]).to eq("bytes 24-33/124")
      expect(response.body).to eq("0123456789")
    end

    it "se téléchargent sous leur nom quand le navigateur ne sait pas les lire" do
      get video_map_feature_path(feature, photo_id: attach_video.id, download: 1)
      expect(response.media_type).to eq("video/quicktime")
      expect(response.headers["Content-Disposition"]).to include("attachment", "vanne.mov")
    end

    it "restent derrière la section Carte, et une photo n'est pas une vidéo" do
      video = attach_video
      attach_photos(feature, 1)
      get video_map_feature_path(feature, photo_id: feature.photos.last.id)
      expect(response).to have_http_status(:not_found)

      sign_out user
      get video_map_feature_path(feature, photo_id: video.id)
      expect(response).to redirect_to(new_user_session_path)
    end

    it "refusent un autre format, sans rien joindre" do
      blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("RIFF\x00\x00\x00\x00AVI LIST".b), filename: "vieux.avi", content_type: "video/x-msvideo", identify: false)
      patch map_feature_path(feature), headers: sheet_format, params: { map_feature: { photos: [blob.signed_id] } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(sheet_errors).to include("vieux.avi")
      expect(feature.reload.photos).to be_empty
    end
  end
end
