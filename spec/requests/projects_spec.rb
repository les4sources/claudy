require "rails_helper"

# Projets (Michael 2026-10-24, « s'inspirer de Basecamp ») : cartes par pôle,
# page du projet en listes à cocher, fiche d'une action avec sa discussion.
# Écrans React, données de `Projects::PageProps`.
RSpec.describe "Projets façon Basecamp", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:human) { Human.create!(name: "Malau Hulet", email: "malau@les4sources.be") }
  let(:olivier) { Human.create!(name: "Olivier", email: "olivier@les4sources.be") }
  let(:user) { User.create!(email: "projets-v2@les4sources.be", password: "password123", human_id: human.id) }
  let(:team) { Team.create!(name: "Pôle Technique") }
  let(:project) do
    Project.create!(name: "Rénovation de la Glycine", team: team, human: olivier, due_date: Date.current + 30,
                    description: "Remettre la Glycine en état pour l’hiver.")
  end
  let(:bundle) { Bundle.create!(project: project, name: "Préparer le chantier", position: 1) }

  def task(name, status: nil, due: nil, humans: [])
    Task.create!(bundle: bundle, project: project, name: name, status: status, due_date: due).tap { |t| t.humans = humans }
  end

  before { sign_in user }

  describe "la liste" do
    it "range les projets par pôle, avec leur avancement et les actions de la personne" do
      task("Demander les devis", status: "closed")
      task("Prévenir les voisins", due: Date.current - 2, humans: [human])
      Project.create!(name: "Four à pain", team: team, human: olivier, status: "done")

      get "/projects"

      expect_inertia.to render_component("projects/index")
      expect(inertia.props[:phrase]).to include("1 projet avance")
      expect(inertia.props[:myTasks]).to contain_exactly(a_hash_including("name" => "Prévenir les voisins", "project" => project.name))
      group = inertia.props[:groups].sole
      expect(group["name"]).to eq("Pôle Technique")
      expect(group["projects"].sole).to include("name" => project.name, "excerpt" => "Remettre la Glycine en état pour l’hiver.",
                                                "doneCount" => 1, "totalCount" => 2, "overdueCount" => 1, "status" => nil)
    end

    it "garde les projets terminés dans leur propre vue" do
      project
      Project.create!(name: "Four à pain", team: team, human: olivier, status: "done")

      get "/projects", params: { vue: "done" }

      expect(inertia.props[:groups].sole["projects"].pluck("name")).to eq(["Four à pain"])
    end
  end

  describe "la page d'un projet" do
    it "liste ce qui reste à faire, ce qui est fait à part, sans les actions annulées" do
      task("Demander les devis", status: "closed")
      task("Louer l’échafaudage", status: "in_progress", humans: [olivier])
      task("Commander le bois", due: Date.current - 1)
      task("Annulée", status: "canceled")

      get "/projects/#{project.id}"

      expect_inertia.to render_component("projects/show")
      list = inertia.props[:lists].sole
      expect(list["name"]).to eq("Préparer le chantier")
      expect(list["doneTasks"].pluck("name", "done")).to eq([["Demander les devis", true]])
      expect(list["openTasks"].to_h { |row| [row["name"], row["humans"].pluck("name")] })
        .to eq("Louer l’échafaudage" => ["Olivier"], "Commander le bois" => [])
      expect(list["openTasks"].find { |row| row["name"] == "Commander le bois" }["due"]).to include("late" => true)
      expect(inertia.props.values_at(:doneCount, :totalCount, :overdueCount)).to eq([1, 3, 1])
      expect(inertia.props[:project]["carrier"]).to include("name" => "Olivier")
    end

    it "se modifie, et garde son nom si on l'efface" do
      patch "/projects/#{project.id}", params: { project: { status: "paused", team_id: team.id } }
      expect(response).to redirect_to("/projects/#{project.id}")
      expect(project.reload.status).to eq("paused")

      patch "/projects/#{project.id}", params: { project: { name: "" } }
      expect(response).to redirect_to("/projects/#{project.id}/edit")
      follow_redirect!
      expect(inertia.props[:errors]).to have_key("name")
    end

    it "se supprime sans quitter la base" do
      delete "/projects/#{project.id}"

      expect(response).to redirect_to("/projects")
      expect(Project.find_by(id: project.id)).to be_nil
      expect(project.reload.deleted_at).to be_present
    end
  end

  describe "les groupes d'actions" do
    it "se créent, se renomment et se suppriment depuis la page du projet" do
      post "/bundles", params: { bundle: { name: "Le chantier", project_id: project.id } }
      expect(response).to redirect_to("/projects/#{project.id}")
      created = project.bundles.find_by!(name: "Le chantier")

      patch "/bundles/#{created.id}", params: { bundle: { name: "Les travaux" } }
      expect(response).to redirect_to("/projects/#{project.id}")
      expect(created.reload.name).to eq("Les travaux")

      delete "/bundles/#{created.id}"
      expect(response).to redirect_to("/projects/#{project.id}")
      expect(project.bundles.find_by(id: created.id)).to be_nil
    end
  end

  describe "les actions" do
    it "s'ajoutent sur la page du projet, confiées à quelqu'un" do
      post "/tasks", params: { task: { name: "Réserver la benne", bundle_id: bundle.id, project_id: project.id,
                                       human_ids: [olivier.id.to_s], due_date: Date.current + 3 } }

      expect(response).to redirect_to("/projects/#{project.id}")
      expect(Task.find_by!(name: "Réserver la benne").humans).to eq([olivier])
    end

    it "refusent deux fois le même nom dans un groupe, pas dans deux groupes" do
      task("Commander le bois")
      other = Bundle.create!(project: project, name: "Le chantier")
      expect(Task.new(bundle: other, project: project, name: "Commander le bois")).to be_valid

      post "/tasks", params: { task: { name: "Commander le bois", bundle_id: bundle.id, project_id: project.id } }

      follow_redirect!
      expect(inertia.props[:errors]).to eq("name" => "Ce groupe a déjà une action à ce nom.")
    end

    it "se cochent là où l'on est, et se rouvrent" do
      item = task("Prévenir les voisins")

      patch "/tasks/#{item.id}", params: { task: { status: "closed" } }, headers: { "Referer" => project_url(project) }
      expect(response).to redirect_to(project_url(project))
      expect(item.reload).to be_closed

      patch "/tasks/#{item.id}", params: { task: { status: "open" } }
      expect(response).to redirect_to("/tasks/#{item.id}")
      expect(item.reload.status).to eq("open")
    end

    it "ont leur fiche, avec le reste du groupe et la discussion" do
      item = task("Prévenir les voisins", humans: [human], due: Date.current - 1)
      task("Louer l’échafaudage")
      task("Demander les devis", status: "closed")

      get "/tasks/#{item.id}"

      expect_inertia.to render_component("tasks/show")
      expect(inertia.props[:task]).to include("name" => "Prévenir les voisins", "late" => true, "done" => false)
      expect(inertia.props[:task]["humans"].sole["person"]).to include("name" => "Malau Hulet")
      expect(inertia.props[:siblings].pluck("name")).to eq(["Louer l’échafaudage"])
      expect(inertia.props[:thread]).to be_present
    end

    it "se modifient : personnes, statut, notes" do
      item = task("Prévenir les voisins", humans: [human])
      get "/tasks/#{item.id}/edit"
      expect(inertia.props[:task]).to include("humanIds" => [human.id], "status" => "open")

      patch "/tasks/#{item.id}", params: { task: { name: item.name, human_ids: [olivier.id], status: "in_progress", description: "<p>Par écrit</p>" } }

      expect(response).to redirect_to("/tasks/#{item.id}")
      expect(item.reload).to have_attributes(status: "in_progress", humans: [olivier])
      expect(item.description.to_plain_text).to eq("Par écrit")
    end

    it "se suppriment en revenant au projet" do
      item = task("Prévenir les voisins")

      delete "/tasks/#{item.id}"

      expect(response).to redirect_to("/projects/#{project.id}")
      expect(Task.find_by(id: item.id)).to be_nil
    end

    it "n'ont plus de liste à part" do
      get "/tasks"
      expect(response).to redirect_to("/projects")
    end
  end

  it "prévient qui porte le projet d'un commentaire sur une action" do
    item = task("Prévenir les voisins", humans: [human])
    olivier_user = User.create!(email: "olivier@les4sources.be", password: "password123", human_id: olivier.id)

    expect(item.comment_recipients).to contain_exactly(user, olivier_user)
    expect(project.comment_recipients).to eq([olivier_user])
  end
end
