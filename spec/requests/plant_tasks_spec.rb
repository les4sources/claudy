require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Epic #348, phase 7 — les tâches d'une plante : même composant que celles des
# objets de la carte (phase 6), filière `nourricier` par défaut, porteur tiré
# de la route ; le carnet et la vue « ce mois-ci » comptent aussi les plantes.
RSpec.describe "Carte du domaine — tâches d'une plante (epic #348, phase 7)", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "agent-taches-plantes@les4sources.be", password: "password123") }
  let(:plant) { Plant.create!(name: "Pommier du haut", zone: "Verger") }
  let(:placed) { Plant.create!(name: "Poirier Conférence", zone: "Verger").place!(latitude: 50.34, longitude: 4.905) }

  def tasks = sheet["tasks"]

  it "exige une session Devise" do
    post plant_map_tasks_path(plant), headers: sheet_format, params: { map_task: { label: "Taille", months: ["2"] } }
    expect(MapTask.count).to eq(0)
  end

  context "connecté" do
    before { sign_in user }

    describe "la section Tâches de la fiche plante" do
      it "liste les tâches, propose d'en ajouter (filière nourricier) et mène au carnet" do
        plant.map_tasks.create!(label: "Taille d'hiver", months: [2], frequency: "tous les ans")

        sheet_at(plant_path(plant))

        expect(tasks).to include("createUrl" => plant_map_tasks_path(plant), "sector" => "nourricier",
                                 "notebookUrl" => map_carnet_path(sector: "nourricier"))
        expect(tasks["list"].sole).to include("label" => "Taille d'hiver", "frequency" => "tous les ans", "months" => [2])
      end
    end

    describe "POST /map/plants/:plant_id/tasks" do
      it "crée la tâche sur la plante, filière nourricier par défaut, et rend la fiche à jour" do
        post plant_map_tasks_path(plant), headers: sheet_format, params: {
          map_task: { label: "Paillage", months: ["", "3", "10"], subject_type: "MapFeature", subject_id: 999 }
        }

        expect(response).to have_http_status(:ok)
        task = MapTask.sole
        expect([task.subject, task.sector, task.months, task.created_by]).to eq([plant, "nourricier", [3, 10], user])
        expect(sheet).to include("kind" => "plant", "id" => plant.id)
        expect(tasks["list"].pluck("label")).to eq(["Paillage"])
      end

      it "refuse lisiblement (422) une tâche sans libellé" do
        post plant_map_tasks_path(plant), headers: sheet_format, params: { map_task: { label: "", months: ["3"] } }

        expect(response).to have_http_status(:unprocessable_content)
        expect(MapTask.count).to eq(0)
        expect(sheet_errors).to include("Libellé")
      end

      it "n'ajoute rien à une plante supprimée" do
        plant.soft_delete!(validate: false)
        expect { post plant_map_tasks_path(plant), headers: sheet_format, params: { map_task: { label: "Taille" } } }
          .to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    describe "modification et suppression" do
      let!(:task) { plant.map_tasks.create!(label: "Taille", months: [2]) }

      it "modifie la tâche d'une plante et rend sa fiche" do
        patch map_task_path(task), headers: sheet_format, params: { map_task: { label: "Taille douce", months: ["2", "7"] } }

        expect(response).to have_http_status(:ok)
        expect(tasks["list"].pluck("label")).to eq(["Taille douce"])
        expect(task.reload.slice(:label, :months)).to eq("label" => "Taille douce", "months" => [2, 7])
      end

      it "supprime (soft) la tâche d'une plante" do
        delete map_task_path(task), headers: sheet_format

        expect(response).to have_http_status(:ok)
        expect(MapTask.count).to eq(0)
        expect(tasks["list"]).to be_empty
      end
    end

    describe "le carnet" do
      it "liste les tâches des plantes : vers leur point si placées, sinon vers leur fiche" do
        plant.map_tasks.create!(label: "Taille du pommier", months: [2])
        placed.map_tasks.create!(label: "Taille du poirier", months: [2])

        get map_carnet_path

        expect(response).to have_http_status(:ok)
        subjects = inertia.props[:months][1]["tasks"].map { |task| task["subject"].values_at("name", "url") }
        expect(subjects).to contain_exactly(["Pommier du haut", map_path(plant: plant.id)],
                                            ["Poirier Conférence", map_path(feature: placed.map_feature_id)])
      end

      it "range les tâches des plantes dans la filière nourricier" do
        plant.map_tasks.create!(label: "Taille du pommier", months: [2])

        get map_carnet_path(sector: "terrain")
        expect(response.body).not_to include("Taille du pommier")
        get map_carnet_path(sector: "nourricier")
        expect(response.body).to include("Taille du pommier")
      end

      it "écarte les tâches d'une plante supprimée" do
        plant.map_tasks.create!(label: "Taille du pommier", months: [2])
        plant.soft_delete!(validate: false)

        get map_carnet_path
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("Taille du pommier")
      end
    end

    describe "GET /map/tasks/current.json" do
      it "renvoie le point des plantes placées ayant une tâche du mois, pas les plantes à placer" do
        layer = MapLayer.for_kind(:management)
        zone = layer.map_features.create!(
          feature_kind: "zone", name_i18n: { "fr" => "Prairie" },
          geometry: { "type" => "Polygon", "coordinates" => [[[4.905, 50.340], [4.906, 50.340], [4.906, 50.341], [4.905, 50.340]]] }
        )
        zone.map_tasks.create!(label: "Fauche", months: [6])
        placed.map_tasks.create!(label: "Éclaircissage", months: [6])
        plant.map_tasks.create!(label: "Paillage", months: [6])
        Plant.create!(name: "Cerisier").place!(latitude: 50.341, longitude: 4.906).map_tasks.create!(label: "Taille", months: [8])

        travel_to(Date.new(2026, 6, 10)) { get map_tasks_current_path(format: :json) }

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["feature_ids"]).to contain_exactly(zone.id, placed.map_feature_id)
      end
    end
  end
end
