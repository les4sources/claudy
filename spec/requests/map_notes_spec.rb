require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Epic #348, phase 7 — les notes datées sur la fiche plante : liste
# antéchronologique, ajout inline (date par défaut aujourd'hui), suppression
# (soft-delete).
RSpec.describe "Carte du domaine — notes datées d'une plante (epic #348, phase 7)", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "agent-notes@les4sources.be", password: "password123") }
  let(:plant) { Plant.create!(name: "Pommier du haut", zone: "Verger") }

  it "exige une session Devise" do
    post plant_map_notes_path(plant), headers: sheet_format, params: { map_note: { body: "Gel" } }
    expect(MapNote.count).to eq(0)
  end

  context "connecté" do
    before { sign_in user }

    it "liste les notes de la plus récente à la plus ancienne, date en clair" do
      plant.map_notes.create!(body: "Floraison", noted_on: Date.new(2026, 4, 12))
      plant.map_notes.create!(body: "Bourgeons gelés", noted_on: Date.new(2026, 5, 3), author: user)

      notes = sheet_at(plant_path(plant))["notes"]

      expect(notes["list"].map { |note| note.values_at("body", "date") }).to eq([["Bourgeons gelés", "3 mai 2026"], ["Floraison", "12 avril 2026"]])
      expect(notes).to include("today" => Date.current.iso8601, "createUrl" => plant_map_notes_path(plant))
    end

    describe "POST" do
      it "ajoute une note datée d'aujourd'hui par défaut, signée, et rend la fiche à jour" do
        travel_to(Time.zone.local(2026, 5, 3, 10)) do
          post plant_map_notes_path(plant), headers: sheet_format, params: { map_note: { body: "  Bourgeons gelés  " } }
        end

        expect(response).to have_http_status(:ok)
        note = plant.map_notes.sole
        expect([note.body, note.noted_on, note.author]).to eq(["Bourgeons gelés", Date.new(2026, 5, 3), user])
        expect(sheet["notes"]["list"].sole).to include("body" => "Bourgeons gelés", "date" => "3 mai 2026", "author" => user.display_name)
      end

      it "garde la date choisie" do
        post plant_map_notes_path(plant), headers: sheet_format, params: { map_note: { body: "Taille", noted_on: "2026-02-14" } }
        expect(plant.map_notes.sole.noted_on).to eq(Date.new(2026, 2, 14))
      end

      it "refuse lisiblement (422) une note vide" do
        post plant_map_notes_path(plant), headers: sheet_format, params: { map_note: { body: "  ", noted_on: "2026-02-14" } }

        expect(response).to have_http_status(:unprocessable_content)
        expect(MapNote.count).to eq(0)
        expect(sheet_errors).to include("La note est vide")
      end
    end

    describe "DELETE" do
      it "supprime la note (soft-delete)" do
        note = plant.map_notes.create!(body: "Floraison")

        delete plant_map_note_path(plant, note), headers: sheet_format

        expect(response).to have_http_status(:ok)
        expect(MapNote.count).to eq(0)
        expect(MapNote.unscoped.find(note.id).deleted_at).to be_present
        expect(sheet["notes"]["list"]).to be_empty
      end

      it "ne supprime pas la note d'une autre plante" do
        other = Plant.create!(name: "Poirier")
        note = other.map_notes.create!(body: "Floraison")

        expect { delete plant_map_note_path(plant, note), headers: sheet_format }.to raise_error(ActiveRecord::RecordNotFound)
        expect(note.reload.deleted_at).to be_nil
      end
    end
  end
end
