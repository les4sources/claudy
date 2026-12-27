require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Epic #348, phase 7 — le calendrier de récolte sur la fiche plante : grille
# parties × mois, héritage de l'espèce, personnalisation, édition de
# l'ensemble, retour à l'espèce.
RSpec.describe "Carte du domaine — calendrier de récolte d'une plante (epic #348, phase 7)", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "agent-recoltes@les4sources.be", password: "password123") }
  let(:apple) { PlantSpecies.create!(name: "Pommier", latin_name: "Malus domestica") }
  let(:plant) { Plant.create!(name: "Pommier du haut", plant_species: apple, zone: "Verger") }

  def harvest = sheet["harvest"]
  def windows = harvest["windows"].map { |window| window.values_at("part", "months") }

  it "exige une session Devise" do
    patch plant_harvest_path(plant), headers: sheet_format, params: { harvest: { parts: { fruit: ["9"] } } }
    expect(plant.harvest_windows.count).to eq(0)
  end

  context "connecté" do
    before { sign_in user }

    describe "la grille de la fiche" do
      it "montre le calendrier hérité de l'espèce" do
        apple.harvest_windows.create!(part: "fruit", months: [9, 10])
        apple.harvest_windows.create!(part: "flower", months: [4])

        sheet_at(plant_path(plant))

        expect(harvest).to include("inherited" => true, "species" => "Pommier")
        # Fleur avant fruit : l'ordre des parties.
        expect(windows).to eq([["flower", [4]], ["fruit", [9, 10]]])
      end

      it "est vide quand ni la plante ni l'espèce n'ont de calendrier" do
        sheet_at(plant_path(plant))

        expect(harvest).to include("windows" => [], "species" => nil, "url" => plant_harvest_path(plant))
        expect(harvest["parts"]).to be_present
      end
    end

    describe "POST customize" do
      it "copie toutes les fenêtres de l'espèce sur la plante" do
        apple.harvest_windows.create!(part: "fruit", months: [9, 10])
        apple.harvest_windows.create!(part: "leaf", months: [5])

        post customize_plant_harvest_path(plant), headers: sheet_format

        expect(response).to have_http_status(:ok)
        expect(plant.harvest_windows.reload.map { |w| [w.part, w.months] }).to eq([["leaf", [5]], ["fruit", [9, 10]]])
        expect(apple.harvest_windows.count).to eq(2)
        expect(harvest).to include("inherited" => false, "species" => "Pommier")
      end

      it "ne duplique rien si la plante a déjà son calendrier" do
        apple.harvest_windows.create!(part: "fruit", months: [9])
        plant.harvest_windows.create!(part: "fruit", months: [8])

        post customize_plant_harvest_path(plant), headers: sheet_format

        expect(plant.harvest_windows.reload.map(&:months)).to eq([[8]])
      end
    end

    describe "PATCH (remplace l'ensemble des fenêtres propres)" do
      it "enregistre les parties envoyées et supprime les autres" do
        plant.harvest_windows.create!(part: "fruit", months: [9])
        plant.harvest_windows.create!(part: "flower", months: [4])

        patch plant_harvest_path(plant), headers: sheet_format, params: {
          harvest: { parts: { fruit: ["", "8", "9", "10"], seed: ["", "11"], bogus: ["1"] } }
        }

        expect(response).to have_http_status(:ok)
        expect(plant.harvest_windows.reload.map { |w| [w.part, w.months] }).to eq([["fruit", [8, 9, 10]], ["seed", [11]]])
        expect(windows).to eq([["fruit", [8, 9, 10]], ["seed", [11]]])
      end

      it "refuse lisiblement (422) une partie sans mois, sans rien toucher" do
        plant.harvest_windows.create!(part: "fruit", months: [9])

        patch plant_harvest_path(plant), headers: sheet_format, params: { harvest: { parts: { fruit: ["", "10"], leaf: [""] } } }

        expect(response).to have_http_status(:unprocessable_content)
        expect(sheet_errors).to eq("Feuille : coche au moins un mois, ou retire la partie.")
        expect(plant.harvest_windows.reload.map(&:months)).to eq([[9]])
      end

      it "refuse un mois hors calendrier (422) et annule toute l'opération" do
        plant.harvest_windows.create!(part: "fruit", months: [9])

        patch plant_harvest_path(plant), headers: sheet_format, params: { harvest: { parts: { fruit: ["13"] } } }

        expect(response).to have_http_status(:unprocessable_content)
        expect(sheet_errors).to include("Fruit : les mois doivent être compris entre 1 et 12.")
        expect(plant.harvest_windows.reload.map(&:months)).to eq([[9]])
      end
    end

    describe "DELETE (retour au calendrier de l'espèce)" do
      it "supprime les fenêtres propres : la plante hérite de nouveau" do
        apple.harvest_windows.create!(part: "fruit", months: [9, 10])
        plant.harvest_windows.create!(part: "fruit", months: [7])

        delete plant_harvest_path(plant), headers: sheet_format

        expect(response).to have_http_status(:ok)
        expect(plant.harvest_windows.reload).to be_empty
        expect(apple.harvest_windows.count).to eq(1)
        expect(harvest["inherited"]).to be(true)
        expect(windows).to eq([["fruit", [9, 10]]])
      end
    end

    it "ne touche pas une plante supprimée" do
      plant.soft_delete!(validate: false)
      expect { post customize_plant_harvest_path(plant), headers: sheet_format }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end
end
