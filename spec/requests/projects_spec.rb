require "rails_helper"

# Les projets, un espace pour avancer à plusieurs (Michael, 2026-12-30) : une
# colonne, L'essentiel puis un onglet par élément. Écrans React.
RSpec.describe "Projets", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:human) { Human.create!(name: "Malau Hulet", email: "malau@les4sources.be") }
  let(:olivier) { Human.create!(name: "Olivier", email: "olivier@les4sources.be") }
  let(:user) { User.create!(email: "malau@les4sources.be", password: "password123", human_id: human.id) }
  let(:olivier_user) { User.create!(email: "olivier@les4sources.be", password: "password123", human_id: olivier.id) }
  let(:team) { Team.create!(name: "Pôle Technique") }
  let(:project) { Project.create!(name: "Rénovation de la Glycine", team: team, carriers: [olivier], due_date: Date.new(2027, 1, 30)) }
  let(:bundle) { Bundle.create!(project: project, name: "Préparer le chantier", position: 1) }

  def task(name, status: nil, due: nil, humans: [], bundle: self.bundle)
    Task.create!(bundle: bundle, project: project, name: name, status: status, due_date: due).tap { |t| t.humans = humans }
  end

  def topic(title = "Quel échafaudage ?", body: "On loue ou on achète ?", author: olivier_user)
    Projects::StartTopic.new(project: project, author: author).tap { |service| service.run!(title: title, body: body) }.topic
  end

  before do
    travel_to Time.zone.local(2026, 12, 30, 10)
    sign_in user
  end

  after { travel_back }

  describe "la liste" do
    it "met d'abord les projets qu'on porte, puis ceux des autres, en pause et terminés" do
      task("Prévenir les voisins")
      project.points.create!(author: olivier_user, body: "Le toit est fini.")
      Project.create!(name: "Mare", team: team, carriers: [human, olivier])
      Project.create!(name: "Sauna", team: team, carriers: [olivier], status: "paused")
      Project.create!(name: "Four à pain", team: team, carriers: [olivier], status: "done")

      get "/projects"

      expect_inertia.to render_component("projects/index")
      expect(inertia.props.slice(:mine, :paused, :done).transform_values { |rows| rows.pluck("name") }).to eq("mine" => ["Mare"], "paused" => ["Sauna"], "done" => ["Four à pain"])
      expect(inertia.props[:others].sole).to include("name" => project.name, "point" => "Le toit est fini.", "freeCount" => 1, "stale" => false, "team" => "Pôle Technique")
      expect(inertia.props[:mine].sole["carriers"].pluck("name")).to contain_exactly("Malau Hulet", "Olivier")
    end

    it "dit depuis quand un projet est sans nouvelles" do
      project.update_columns(created_at: 6.weeks.ago)

      get "/projects"

      expect(inertia.props[:others].sole).to include("stale" => true, "news" => "Sans nouvelles depuis 6 semaines")
    end
  end

  describe "créer et modifier" do
    it "se crée à plusieurs porteurs, avec sa première note et un groupe de tâches" do
      post "/projects", params: { project: { name: "Mare", team_id: team.id, carrier_ids: [human.id, olivier.id], status: "active", purpose: "<p>Pour les grenouilles.</p>" } }

      mare = Project.find_by!(name: "Mare")
      expect(response).to redirect_to("/projects/#{mare.id}")
      expect(mare.carriers).to contain_exactly(human, olivier)
      expect(mare.notes.sole).to have_attributes(title: "Pourquoi ce projet", author: user)
      expect(mare.bundles.sole.name).to eq("À faire")
    end

    it "exige quelqu'un pour le porter" do
      patch "/projects/#{project.id}", params: { project: { carrier_ids: [""] } }

      expect(response).to redirect_to("/projects/#{project.id}/edit")
      follow_redirect!
      expect(inertia.props[:errors]).to have_key("carriers")
      expect(project.reload.carriers).to eq([olivier])
    end

    it "garde son nom si on l'efface" do
      patch "/projects/#{project.id}", params: { project: { name: "" } }

      follow_redirect!
      expect(inertia.props[:errors]).to have_key("name")
    end

    it "se supprime sans quitter la base" do
      delete "/projects/#{project.id}"

      expect(response).to redirect_to("/projects")
      expect(Project.find_by(id: project.id)).to be_nil
      expect(project.reload.deleted_at).to be_present
    end

    it "se porte aussi, et se lâche tant qu'il reste quelqu'un" do
      post "/projects/#{project.id}/carrier"
      expect(project.reload.carriers).to contain_exactly(olivier, human)

      delete "/projects/#{project.id}/carrier"
      expect(project.reload.carriers).to eq([olivier])

      sign_in olivier_user
      delete "/projects/#{project.id}/carrier"
      expect(project.reload.carriers).to eq([olivier])
      expect(flash[:alert]).to include("seule personne")
    end
  end

  describe "L'essentiel" do
    it "dit par où commencer quand le projet est vide" do
      get "/projects/#{project.id}"

      expect_inertia.to render_component("projects/show")
      expect(inertia.props[:now]).to include("empty" => true, "lastVisit" => nil)
      expect(inertia.props[:tabs].map { |tab| tab["count"] }).to eq([nil, 0, 0, 0, 0])
    end

    it "sépare ce qui a bougé depuis la dernière visite, sans ses propres gestes" do
      topic("Vieux sujet")
      get "/projects/#{project.id}"
      travel_to Time.zone.local(2027, 1, 2, 10)
      topic("Quel échafaudage ?")
      topic("Mon sujet", author: user)

      get "/projects/#{project.id}"

      now = inertia.props[:now]
      expect(now["news"].sole).to include("verb" => "a lancé", "what" => "Quel échafaudage ?", "quote" => "On loue ou on achète ?")
      expect(now["lastVisit"]).to be_present
      expect(now["earlier"].pluck("what")).to include("Vieux sujet", "Mon sujet")
      expect(inertia.props[:tabs].find { |tab| tab["key"] == "topics" }).to include("count" => 3, "fresh" => true)
    end
  end

  describe "où on en est" do
    it "se partage en une phrase" do
      post "/projects/#{project.id}/points", params: { point: { body: "Le toit est fini." } }
      follow_redirect!

      expect(inertia.props[:point]).to include("body" => "Le toit est fini.", "stale" => false)
      expect(inertia.props[:point]["author"]).to include("me" => true)
    end
  end

  describe "les tâches" do
    it "se lisent par groupe, à faire d'abord, sans les annulées" do
      task("Demander les devis", status: "closed")
      task("Louer l’échafaudage", status: "in_progress", humans: [olivier])
      task("Commander le bois", due: Date.new(2026, 12, 29))
      task("Annulée", status: "canceled")

      get "/projects/#{project.id}", params: { vue: "taches", filtre: "libres" }

      group = inertia.props[:groups].find { |one| one["name"] == "Préparer le chantier" }
      expect(group["tasks"].pluck("name", "done")).to eq([["Commander le bois", false], ["Louer l’échafaudage", false], ["Demander les devis", true]])
      expect(group["tasks"].first["due"]).to include("late" => true)
      expect(inertia.props[:filter]).to eq("free")
      expect(inertia.props[:tabs].find { |tab| tab["key"] == "tasks" }["count"]).to eq(2)
    end

    it "s'ajoutent sans choisir de groupe, là où l'on est" do
      post "/tasks", params: { task: { name: "Réserver la benne", project_id: project.id } }, headers: { "Referer" => project_url(project) }

      expect(response).to redirect_to(project_url(project))
      expect(Task.find_by!(name: "Réserver la benne").bundle.name).to eq("À faire")
    end

    it "refusent deux fois le même nom dans un groupe" do
      task("Commander le bois")

      post "/tasks", params: { task: { name: "Commander le bois", bundle_id: bundle.id, project_id: project.id } }

      follow_redirect!
      expect(inertia.props[:errors]["name"]).to be_present
    end

    it "se prennent en main et se lâchent" do
      item = task("Prévenir les voisins")

      post "/tasks/#{item.id}/take"
      expect(item.reload.humans).to eq([human])

      delete "/tasks/#{item.id}/take"
      expect(item.reload.humans).to be_empty
    end

    it "se cochent là où l'on est, et se rouvrent" do
      item = task("Prévenir les voisins")

      patch "/tasks/#{item.id}", params: { task: { status: "closed" } }, headers: { "Referer" => project_url(project) }
      expect(response).to redirect_to(project_url(project))
      expect(item.reload).to be_closed

      patch "/tasks/#{item.id}", params: { task: { status: "open" } }
      expect(item.reload.status).to eq("open")
    end

    it "ont une adresse, qui les ouvre dans leur projet" do
      item = task("Prévenir les voisins")

      get "/tasks/#{item.id}"

      expect(response).to redirect_to("/projects/#{project.id}?tache=#{item.id}&vue=taches")
      follow_redirect!
      expect(inertia.props[:openTask]).to eq(item.id)
    end

    it "se modifient : personnes, groupe, statut, précisions" do
      item = task("Prévenir les voisins", humans: [human])
      autre = Bundle.create!(project: project, name: "Le chantier")
      get "/tasks/#{item.id}/edit"
      expect(inertia.props[:task]).to include("humanIds" => [human.id], "status" => "open", "bundleId" => bundle.id.to_s)

      patch "/tasks/#{item.id}", params: { task: { name: item.name, human_ids: [olivier.id], bundle_id: autre.id, status: "in_progress", description: "<p>Par écrit</p>" } }

      expect(item.reload).to have_attributes(status: "in_progress", humans: [olivier], bundle: autre)
      expect(item.description.to_plain_text).to eq("Par écrit")
    end

    it "se suppriment en revenant au projet" do
      item = task("Prévenir les voisins")

      delete "/tasks/#{item.id}"

      expect(response).to redirect_to("/projects/#{project.id}?vue=taches")
      expect(Task.find_by(id: item.id)).to be_nil
    end

    it "se rangent dans des groupes qu'on crée, renomme et supprime" do
      post "/bundles", params: { bundle: { name: "Le chantier", project_id: project.id } }
      created = project.bundles.find_by!(name: "Le chantier")
      patch "/bundles/#{created.id}", params: { bundle: { name: "Les travaux" } }
      expect(created.reload.name).to eq("Les travaux")
      delete "/bundles/#{created.id}"
      expect(response).to redirect_to("/projects/#{project.id}?vue=taches")
      expect(project.bundles.find_by(id: created.id)).to be_nil
    end
  end

  describe "les discussions" do
    it "se lancent, et préviennent tous les porteurs" do
      olivier_user
      post "/projects/#{project.id}/topics", params: { topic: { title: "Quel échafaudage ?" } }

      created = project.topics.sole
      expect(response).to redirect_to("/projects/#{project.id}?sujet=#{created.id}&vue=discussions")
      expect(created.comments.sole.body.to_plain_text).to eq("Quel échafaudage ?")
      expect(Notification.where(recipient: olivier_user).sole.url).to include("sujet=#{created.id}")
    end

    it "s'ouvrent d'office quand il n'y en a qu'une, et comptent ce qu'on n'a pas lu sinon" do
      seule = topic
      get "/projects/#{project.id}", params: { vue: "discussions" }
      expect(inertia.props[:topic]).to include("id" => seule.id)

      travel 1.hour
      topic("Un autre sujet")
      get "/projects/#{project.id}", params: { vue: "discussions" }
      expect(inertia.props[:topic]).to be_nil
      expect(inertia.props[:topics].pluck("title", "unread")).to eq([["Un autre sujet", 1], ["Quel échafaudage ?", 0]])
    end

    it "font d'un message une tâche" do
      sujet = topic(body: "Appeler la mairie pour l’occupation du trottoir")

      post "/projects/#{project.id}/topics/#{sujet.id}/task", params: { comment_id: sujet.comments.sole.id }

      expect(project.tasks.sole.name).to eq("Appeler la mairie pour l’occupation du trottoir")
    end

    it "notent une décision, au registre et sur le projet" do
      sujet = topic

      post "/projects/#{project.id}/topics/#{sujet.id}/decision", params: { decision: { text: "On loue pour deux mois." } }

      expect(Decision.sole).to have_attributes(title: "On loue pour deux mois.", project: project, project_topic: sujet, recorded_by: human)
      get "/projects/#{project.id}"
      expect(inertia.props[:now]["decisions"].pluck("title")).to eq(["On loue pour deux mois."])
      get "/projects/#{project.id}", params: { vue: "discussions" }
      expect(inertia.props[:topic]["decisions"].pluck("text")).to eq(["On loue pour deux mois."])
      get "/decisions/#{Decision.sole.id}"
      expect(inertia.props[:decision]["project"]).to include("name" => project.name)
    end

    it "se mettent une seule fois à l'ordre du jour du prochain rassemblement" do
      category = GatheringCategory.create!(name: "Réunion", color: "#224246")
      gathering = Gathering.create!(name: "Collectif", gathering_category: category, starts_at: 5.days.from_now, ends_at: 5.days.from_now + 2.hours)
      sujet = topic

      2.times { post "/projects/#{project.id}/topics/#{sujet.id}/agenda" }

      expect(gathering.agenda_items.sole.title).to eq("Quel échafaudage ?")
      expect(flash[:alert]).to include("déjà à l’ordre du jour")
      get "/projects/#{project.id}", params: { vue: "discussions" }
      expect(inertia.props[:topic]["agenda"]["url"]).to eq("/gatherings/#{gathering.id}")
    end

    it "partent d'une tâche, une seule discussion par tâche" do
      item = task("Louer l’échafaudage")
      get "/projects/#{project.id}", params: { vue: "discussions", parler: item.id }
      expect(inertia.props[:draft]).to eq("taskId" => item.id, "title" => "Louer l’échafaudage")

      post "/projects/#{project.id}/topics", params: { topic: { title: item.name, task_id: item.id } }

      expect(item.reload.topic).to eq(project.topics.sole)
      get "/projects/#{project.id}", params: { vue: "taches" }
      row = inertia.props[:groups].flat_map { |group| group["tasks"] }.sole
      expect(row).to include("messagesCount" => 1)
      expect(row["talkUrl"]).to include("sujet=#{item.topic.id}")
    end
  end

  describe "les notes" do
    it "s'ouvrent prêtes à écrire, et gardent les textes d'avant" do
      post "/projects/#{project.id}/notes", params: { note: { title: "Les devis" } }
      note = project.notes.sole
      follow_redirect!
      expect(inertia.props[:note]).to include("title" => "Les devis", "writing" => true)

      patch "/projects/#{project.id}/notes/#{note.id}", params: { note: { title: "Les devis", body: "<p>Premier texte</p>" } }
      travel 1.day
      patch "/projects/#{project.id}/notes/#{note.id}", params: { note: { title: "Les devis", body: "<p>Second texte</p>" } }
      follow_redirect!
      former = inertia.props[:note]["former"].first
      expect(former["html"]).to include("Premier texte")

      post "/projects/#{project.id}/notes/#{note.id}/restore", params: { version: former["id"] }
      expect(note.reload.body.to_plain_text).to eq("Premier texte")
    end
  end

  describe "les documents" do
    it "se déposent à plusieurs, dans le dossier du projet de la section Documents" do
      files = %w[devis.pdf plan.pdf].map { |name| Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4 #{name}"), "application/pdf", original_filename: name) }

      post "/projects/#{project.id}/documents", params: { files: { "0" => files.first, "1" => files.last } }

      expect(project.reload.document_folder.path_label).to eq("Projets › Rénovation de la Glycine")
      get "/projects/#{project.id}", params: { vue: "documents" }
      expect(inertia.props[:documents].pluck("name")).to contain_exactly("devis.pdf", "plan.pdf")

      patch "/projects/#{project.id}", params: { project: { name: "La Glycine" } }
      expect(project.document_folder.reload.name).to eq("La Glycine")
    end
  end

  it "ne crée pas de dossier quand aucun fichier n'est choisi" do
    post "/projects/#{project.id}/documents"

    expect(flash[:alert]).to eq("Choisis au moins un fichier.")
    expect(project.reload.document_folder).to be_nil
  end

  it "reste réservé aux Sourciers" do
    user.update!(access_roles: ["kid"])

    get "/projects/#{project.id}"

    expect(response).to redirect_to(/./)
  end
end
