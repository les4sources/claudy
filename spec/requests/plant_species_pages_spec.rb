require "rails_helper"

# Epic #348, phase 7 — le catalogue des espèces (`/map/especes`) : liste,
# fiche éditable, calendrier de récolte par défaut, variétés, suppression
# refusée tant que des plantes vivantes en dépendent. L'autocomplétion JSON
# reste sur `/map/species.json`.
RSpec.describe "Carte du domaine — espèces (epic #348, phase 7)", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-especes@les4sources.be", password: "password123") }
  let(:html) { Nokogiri::HTML(response.body) }
  let!(:apple) { PlantSpecies.create!(name: "Pommier", latin_name: "Malus domestica", family: "Rosacées") }
  let!(:medlar) { PlantSpecies.create!(name: "Néflier") }
  let!(:reinette) { apple.varieties.create!(name: "Reinette Hernaut") }
  let!(:tree) { Plant.create!(name: "Pommier du verger", number: 7, plant_species: apple, plant_variety: reinette) }

  it "exige une session Devise" do
    get map_especes_path
    expect(response).to have_http_status(:unauthorized).or redirect_to(new_user_session_path)
  end

  context "connecté" do
    before { sign_in user }

    describe "la liste" do
      it "liste les espèces avec nom latin, famille, plantes vivantes et mini-calendrier" do
        apple.harvest_windows.create!(part: "fruit", months: [9, 10])
        Plant.create!(name: "Pommier mort", plant_species: apple, status: "dead")

        get map_especes_path

        expect(response).to have_http_status(:ok)
        expect_inertia.to render_component("plant_species/index")
        rows = inertia.props[:species].index_by { |species| species["name"] }
        expect(rows["Pommier"]).to include("latinName" => "Malus domestica", "family" => "Rosacées", "plants" => 1, "toPlace" => 1,
                                           "windows" => [{ "part" => "fruit", "months" => [9, 10] }])
        expect(rows["Néflier"]["windows"]).to eq([])
        expect(html.at_css("#subnav-map a[aria-current='page']").text).to eq("Espèces")
      end

      it "cherche par nom ou nom latin" do
        get map_especes_path(q: "malus")
        expect(inertia.props[:species].map { |species| species["name"] }).to eq(["Pommier"])
      end

      it "garde l'autocomplétion JSON sur /map/species.json" do
        get map_species_path(format: :json, q: "pom"), headers: { "Accept" => "application/json" }
        expect(JSON.parse(response.body).map { |s| s["name"] }).to eq(["Pommier"])
      end
    end

    describe "la fiche" do
      it "montre calendrier, fiche botanique, variétés et plantes" do
        get map_espece_path(apple)

        expect(response).to have_http_status(:ok)
        expect_inertia.to render_component("plant_species/show")
        expect(inertia.props[:species]).to include("name" => "Pommier", "latinName" => "Malus domestica")
        expect(inertia.props[:varieties]).to eq([{ "id" => reinette.id, "name" => "Reinette Hernaut", "plants" => 1,
                                                   "url" => map_espece_variety_path(apple, reinette) }])
        expect(inertia.props[:plants].first).to include("id" => tree.id, "url" => map_path(plant: tree.id), "detail" => "Reinette Hernaut")
        expect(inertia.props).to include(alive: 1, toPlace: 1, following: 1, canEdit: true)
      end

      it "enregistre la fiche botanique" do
        patch map_espece_path(apple), params: {
          plant_species: { name: "Pommier domestique", hardiness: "-25 °C", height: "5 m", spread: "4 m",
                           common_names: "Pommier cultivé", wikipedia_url: "https://fr.wikipedia.org/wiki/Pommier",
                           exposure: ["", "Soleil", "Mi-ombre"], edible_parts: ["", "Fruit", "Fleur"], notes: "Taille d'hiver." }
        }

        expect(response).to redirect_to(map_espece_path(apple))
        expect(apple.reload).to have_attributes(name: "Pommier domestique", hardiness: "-25 °C", height: "5 m",
                                                exposure: %w[Soleil Mi-ombre], edible_parts: %w[Fruit Fleur])
      end

      it "refuse un nom déjà pris" do
        patch map_espece_path(apple), params: { plant_species: { name: "néflier" } }
        expect(response).to redirect_to(map_espece_path(apple))
        follow_redirect!
        expect(inertia.props[:errors]["name"]).to include("existe déjà dans le catalogue")
        expect(apple.reload.name).to eq("Pommier")
      end
    end

    describe "le calendrier de récolte par défaut" do
      it "remplace les fenêtres de l'espèce" do
        apple.harvest_windows.create!(part: "flower", months: [4])
        patch map_espece_harvest_path(apple), params: { harvest: { parts: { fruit: [9, 10] } } }, as: :json

        expect(response).to redirect_to(map_espece_path(apple))
        expect(apple.reload.harvest_windows.map { |w| [w.part, w.months] }).to eq([["fruit", [9, 10]]])
        # La plante sans calendrier propre suit.
        expect(tree.reload.harvest_months).to eq([9, 10])
      end

      it "refuse une partie sans mois, sans rien effacer" do
        apple.harvest_windows.create!(part: "flower", months: [4])
        patch map_espece_harvest_path(apple), params: { harvest: { parts: { fruit: [] } } }, as: :json

        follow_redirect!
        expect(inertia.props[:errors]["harvest"]).to include("cochez au moins un mois")
        expect(apple.reload.harvest_windows.map(&:part)).to eq(["flower"])
      end

      it "s'efface quand plus rien n'est coché" do
        apple.harvest_windows.create!(part: "fruit", months: [9])
        patch map_espece_harvest_path(apple), params: { harvest: { parts: {} } }, as: :json
        expect(apple.reload.harvest_windows).to be_empty
      end
    end

    describe "les variétés" do
      it "s'ajoutent, se renomment, refusent un doublon" do
        post map_espece_varieties_path(apple), params: { plant_variety: { name: "Boskoop" } }
        expect(response).to redirect_to(map_espece_path(apple))
        boskoop = apple.varieties.find_by!(name: "Boskoop")

        patch map_espece_variety_path(apple, boskoop), params: { plant_variety: { name: "Belle de Boskoop" } }
        expect(boskoop.reload.name).to eq("Belle de Boskoop")

        post map_espece_varieties_path(apple), params: { plant_variety: { name: "reinette hernaut" } }
        expect(flash[:alert]).to include("existe déjà pour cette espèce")
        expect(apple.varieties.count).to eq(2)
      end

      it "ne se supprime pas tant qu'une plante vivante la porte" do
        delete map_espece_variety_path(apple, reinette)
        expect(flash[:alert]).to include("changez-leur de variété")
        expect(PlantVariety.find_by(id: reinette.id)).to be_present
      end
    end

    describe "la suppression" do
      it "est refusée tant que des plantes vivantes en dépendent" do
        delete map_espece_path(apple)
        expect(response).to redirect_to(map_espece_path(apple))
        expect(flash[:alert]).to include("Impossible de supprimer « Pommier » : 1 plante vivante en dépend.")
        expect(PlantSpecies.find_by(id: apple.id)).to be_present
      end

      it "retire une espèce sans plante vivante" do
        tree.update!(status: "dead")
        delete map_espece_path(apple)
        expect(response).to redirect_to(map_especes_path)
        expect(PlantSpecies.find_by(id: apple.id)).to be_nil
      end
    end
  end
end
