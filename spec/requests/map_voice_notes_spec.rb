require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Les notes vocales d'un nœud de réseau (Michael, 2026-12-17) : enregistrées
# au micro sur la fiche, une `MapNote` qui porte un `audio`, texte facultatif.
# Chaque geste rend la fiche du nœud à jour.
RSpec.describe "Carte du domaine — notes vocales d'un nœud de réseau", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "agent-vocal@les4sources.be", password: "password123") }
  let(:water) { MapLayer.ensure_networks!.find { |layer| layer.network == "water" } }
  let(:point) { { "type" => "Point", "coordinates" => [4.905, 50.340] } }
  let(:node) do
    water.map_features.create!(feature_kind: "node", geometry: point, name_i18n: { "fr" => "Vanne principale" },
                               properties: { "node_type" => "valve" })
  end
  let(:recording) { fixture_file_upload("note-vocale.webm", "audio/webm") }

  def voice_notes = sheet["voiceNotes"]

  it "exige une session Devise" do
    post map_feature_voice_notes_path(node), headers: sheet_format, params: { map_note: { audio: recording } }
    expect(MapNote.count).to eq(0)
  end

  context "connecté" do
    before { sign_in user }

    it "propose d'en enregistrer sur la fiche d'un nœud" do
      sheet_at(map_feature_path(node))
      expect(voice_notes).to eq("createUrl" => map_feature_voice_notes_path(node), "list" => [])
    end

    it "ne la montre ni sur un tracé de réseau ni sur un objet de Gestion" do
      line = water.map_features.create!(feature_kind: "line",
                                        geometry: { "type" => "LineString", "coordinates" => [[4.905, 50.34], [4.906, 50.34]] })
      zone = MapLayer.for_kind(:management).map_features.create!(feature_kind: "point", geometry: point)

      [line, zone].each do |feature|
        sheet_at(map_feature_path(feature))
        expect(voice_notes).to be_nil
      end
      expect { post map_feature_voice_notes_path(line), headers: sheet_format, params: { map_note: { audio: recording } } }
        .to raise_error(ActiveRecord::RecordNotFound)
    end

    it "enregistre la note vocale, signée et datée, avec sa légende et sa durée" do
      travel_to(Time.zone.local(2026, 12, 17, 10)) do
        post map_feature_voice_notes_path(node), headers: sheet_format,
                                                 params: { map_note: { audio: recording, body: " Tourner deux fois ", duration_seconds: "12.4" } }
      end

      expect(response).to have_http_status(:ok)
      note = node.map_notes.sole
      expect([note.body, note.noted_on, note.author, note.voice?]).to eq(["Tourner deux fois", Date.new(2026, 12, 17), user, true])
      expect(note.duration_seconds).to eq(12.4)
      expect(note.audio.filename.to_s).to start_with("note-vocale-#{node.id}-").and end_with(".webm")
      expect(voice_notes["list"].sole).to include("date" => "17 décembre 2026", "body" => "Tourner deux fois", "duration" => 12,
                                                  "audioUrl" => be_present)
    end

    it "refuse une note sans enregistrement, et un fichier qui n'est pas de l'audio" do
      post map_feature_voice_notes_path(node), headers: sheet_format, params: { map_note: { body: "Rien" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(sheet_errors).to include("enregistre d'abord ta note")

      post map_feature_voice_notes_path(node), headers: sheet_format,
                                               params: { map_note: { audio: fixture_file_upload("ticket.pdf", "application/pdf") } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(sheet_errors).to include("n'est pas un enregistrement audio lisible")
      expect(MapNote.count).to eq(0)
    end

    it "supprime une note vocale (soft-delete)" do
      note = node.map_notes.new(author: user)
      note.audio.attach(io: file_fixture("note-vocale.webm").open, filename: "n.webm", content_type: "audio/webm")
      note.save!

      delete map_feature_voice_note_path(node, note), headers: sheet_format

      expect(response).to have_http_status(:ok)
      expect(MapNote.count).to eq(0)
      expect(MapNote.unscoped.find(note.id).deleted_at).to be_present
      expect(voice_notes["list"]).to be_empty
    end

    it "les notes vocales ne se mêlent pas aux notes écrites" do
      node.map_notes.create!(body: "Note écrite", author: user)
      vocale = node.map_notes.new(author: user)
      vocale.audio.attach(io: file_fixture("note-vocale.webm").open, filename: "n.webm", content_type: "audio/webm")
      vocale.save!

      sheet_at(map_feature_path(node))
      expect(voice_notes["list"].pluck("id")).to eq([vocale.id])
      expect(MapNote.new.voice?).to be(false)
    end
  end

  context "en lecture seule" do
    let(:reader) { User.create!(email: "lecteur-vocal@les4sources.be", password: "password123", access_roles: ["kid"]) }

    it "écoute sans pouvoir enregistrer ni supprimer" do
      note = node.map_notes.new(author: user)
      note.audio.attach(io: file_fixture("note-vocale.webm").open, filename: "n.webm", content_type: "audio/webm")
      note.save!
      sign_in reader

      expect(sheet_at(map_feature_path(node))["canEdit"]).to be(false)
      expect(voice_notes["list"].sole["audioUrl"]).to be_present

      post map_feature_voice_notes_path(node), headers: sheet_format, params: { map_note: { audio: recording } }
      expect(MapNote.count).to eq(1)
    end
  end
end
