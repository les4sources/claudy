require "rails_helper"

# Issue #323 — le tableau de bord d'UN MEMBRE.
#
# Réunion Pôle Accueil × Cuisine du 2026-09-11. La page existait à moitié : elle
# n'affichait que les tâches du `Human` du compte connecté, et PLANTAIT quand le
# compte n'en avait pas. Elle devient la vue d'un membre désigné, avec sélecteur.
RSpec.describe "Tableau de bord d'un membre", type: :request do
  include Devise::Test::IntegrationHelpers

  let!(:steph)  { Human.create!(name: "Stéphanie Cuisine", email: "steph-dash@les4sources.be", status: "active") }
  let!(:malau)  { Human.create!(name: "Malau Accueil", email: "malau-dash@les4sources.be", status: "active") }

  let(:user_steph)  { User.create!(email: "steph-dash-user@les4sources.be", password: "password123", human: steph) }
  let(:user_global) { User.create!(email: "accueil-dash@les4sources.be", password: "password123") }

  let(:customer) { Customer.create!(email: "dash-client@example.com", first_name: "Groupe", last_name: "Godinne") }
  let(:stay) do
    Stay.create!(customer: customer, source: "manual", status: "confirmed",
                 arrival_date: Date.current + 10, departure_date: Date.current + 12)
  end

  # Tout ce que la page reçoit, à plat : un texte y est, ou n'y est pas.
  def page = inertia.props.to_json

  def notes(rows) = rows.map { |row| row["notes"] }

  def order(**attrs)
    MealOrder.create!({ kind: "repas", people: 8, stay: stay, moment: "midi",
                        skip_notifications: true }.merge(attrs))
  end

  describe "qui on regarde" do
    it "ouvre sur SA propre vue quand le compte est rattaché à un membre" do
      sign_in user_steph
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("pages/dashboard")
      expect(inertia.props[:human]).to eq("id" => steph.id, "name" => "Stéphanie Cuisine")
    end

    # Le plantage corrigé : `current_user.human.tasks` sur `nil`.
    it "rend la page et le sélecteur — jamais une 500 — sur un compte non rattaché" do
      sign_in user_global
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:human]).to be_nil
      expect(inertia.props).not_to have_key(:kitchen)
      expect(inertia.props[:members].pluck("label")).to include("Stéphanie Cuisine", "Malau Accueil")
    end

    it "affiche la vue d'un AUTRE membre quand human_id est passé" do
      sign_in user_steph
      get dashboard_path(human_id: malau.id)

      expect(inertia.props[:human]["name"]).to eq("Malau Accueil")
    end

    it "retombe sur le sélecteur seul quand human_id ne désigne personne" do
      sign_in user_steph
      get dashboard_path(human_id: 0)

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:human]).to be_nil
    end
  end

  describe "le contenu des blocs" do
    before { sign_in user_steph }

    # Un jeu couvrant les quatre cas. Un service accepté que le client n'a pas
    # encore confirmé compte dans les prochains services ET attend le client.
    let!(:a_traiter) do
      order(notes: "BUFFET A TRAITER", date: Date.current + 10,
            validation: "pending", status: "requested", responsible_human: steph)
    end
    let!(:prochain) do
      order(notes: "SERVICE A VENIR", date: Date.current + 11,
            validation: "accepted", status: "confirmed", responsible_human: steph)
    end
    let!(:attente_client) do
      order(notes: "ATTENTE CLIENT", date: Date.current + 12,
            validation: "accepted", status: "requested", responsible_human: steph)
    end
    let!(:passe) do
      order(notes: "SERVICE PASSE", date: Date.current - 5,
            validation: "accepted", status: "confirmed", responsible_human: steph)
    end
    let!(:autre_responsable) do
      order(notes: "LIGNE DE MALAU", date: Date.current + 10,
            validation: "pending", status: "requested", responsible_human: malau)
    end

    it "range chaque ligne là où elle attend quelque chose" do
      get dashboard_path

      kitchen = inertia.props[:kitchen]
      expect(notes(kitchen["pending"])).to eq(["BUFFET A TRAITER"])
      expect(kitchen["days"].flat_map { |day| notes(day["orders"]) }).to eq(["SERVICE A VENIR", "ATTENTE CLIENT"])
      expect(notes(kitchen["unconfirmed"])).to eq(["ATTENTE CLIENT"])
    end

    it "laisse dehors ce qui est passé" do
      get dashboard_path

      expect(page).not_to include("SERVICE PASSE")
    end

    # Le point qui fait toute la valeur de la page : la ligne d'un AUTRE
    # responsable n'apparaît jamais.
    it "n'affiche jamais la ligne d'un autre responsable" do
      get dashboard_path

      expect(page).not_to include("LIGNE DE MALAU")
    end

    it "affiche le total de convives du jour sur les prochains services" do
      order(notes: "DEUXIEME SERVICE", date: Date.current + 11, people: 4,
            validation: "accepted", status: "confirmed", responsible_human: steph)

      get dashboard_path

      expect(inertia.props[:kitchen]["days"].pluck("covers")).to eq([12, 8])
    end

    it "garde ses blocs, vides, quand le membre n'a rien" do
      get dashboard_path(human_id: malau.id)

      expect(inertia.props[:kitchen]).to include("days" => [], "unconfirmed" => [])
    end

    # Les prix sont l'affaire du Pôle Accueil, comme sur la page Cuisine.
    it "n'affiche aucun montant" do
      a_traiter.update!(unit_price_cents: 2_500)

      get dashboard_path

      expect(page).not_to match(/\d+[,.]\d{2}\s*€/)
    end
  end

  describe "les gestes" do
    before { sign_in user_steph }

    let!(:a_traiter) do
      order(notes: "A ACCEPTER", date: Date.current + 10,
            validation: "pending", status: "requested", responsible_human: steph)
    end

    it "« Ok ! » accepte la ligne et revient sur le tableau de bord" do
      patch accept_kitchen_order_path(a_traiter), headers: { "HTTP_REFERER" => dashboard_url }

      expect(a_traiter.reload.validation).to eq("accepted")
      expect(response).to redirect_to(dashboard_url)
    end
  end

  # Le cloisonnement des activités (PR #262) ne doit pas se contourner par une
  # porte nouvelle : `pages` n'est pas dans l'allowlist de `BaseController`, un
  # compte restreint est donc renvoyé sur son planning — ni sa vue, ni celle
  # d'un autre membre via le sélecteur.
  describe "le cloisonnement" do
    let(:porteur) do
      User.create!(email: "porteur-dash@les4sources.be", password: "password123",
                   human: malau, restricted_to_experiences: true)
    end

    before { sign_in porteur }

    it "renvoie un compte cloisonné sur son planning, sans bloc cuisine" do
      get dashboard_path

      expect(response).to redirect_to(experiences_path)
    end

    it "ne laisse pas non plus regarder un autre membre via le sélecteur" do
      get dashboard_path(human_id: steph.id)

      expect(response).to redirect_to(experiences_path)
    end
  end

  # Rentrer une note de frais ou de mission depuis son tableau de bord (Michael
  # 2026-10-17). Les boutons suivent le droit d'écrire en Comptabilité.
  describe "les boutons de notes de frais" do
    def note_path(kind, human = nil)
      new_finance_expense_report_path(kind: kind, human_id: human&.id)
    end

    it "propose les deux notes, au nom du membre affiché" do
      sign_in user_steph
      get dashboard_path(human_id: malau.id)

      expect(inertia.props[:urls]).to include("newExpenseReport" => note_path("expenses", malau),
                                              "newMileageReport" => note_path("mileage", malau))
    end

    it "les propose aussi sur un compte non rattaché, sans bénéficiaire" do
      sign_in user_global
      get dashboard_path

      expect(inertia.props[:urls]).to include("newExpenseReport" => note_path("expenses"), "newMileageReport" => note_path("mileage"))
    end

    it "les propose à l'Administratif, qui écrit en Comptabilité" do
      sign_in User.create!(email: "admin-dash@les4sources.be", password: "password123",
                           human: malau, access_roles: %w[administratif])
      get dashboard_path

      expect(inertia.props[:urls]["newMileageReport"]).to eq(note_path("mileage", malau))
    end

    it "les cache à qui ne peut pas écrire en Comptabilité" do
      sign_in User.create!(email: "comm-dash@les4sources.be", password: "password123",
                           human: malau, access_roles: %w[communication])
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:urls]).to include("newExpenseReport" => nil, "newMileageReport" => nil)
    end
  end

  # Le travail dans le collectif (Michael 2026-10-18) : actions du cycle,
  # actions de rassemblement, prochains rôles du jour. Réservé aux Sourciers,
  # comme les écrans d'où il vient.
  describe "le travail dans le collectif" do
    let!(:cycle) { Cycle.create!(name: "Cycle d'automne", start_date: Date.current - 10, end_date: Date.current + 30) }
    let!(:category) { GatheringCategory.create!(name: "Collectif", color: "emerald") }
    let!(:gathering) do
      Gathering.create!(gathering_category: category, name: "Rassemblement de novembre",
                        starts_at: 3.days.from_now, ends_at: 3.days.from_now + 2.hours)
    end
    let!(:veille) { Role.create!(name: "Veilleur·euse") }

    before do
      CycleAction.create!(human: steph, cycle: cycle, label: "ACTION EN COURS", category: :ponctuelle, hours: 4)
      CycleAction.create!(human: steph, cycle: cycle, label: "ACTION FAITE", category: :ponctuelle, completed: true)
      CycleAction.create!(human: steph, cycle: cycle, label: "ACTION ARCHIVEE", category: :ponctuelle,
                          archived_at: Time.current, outcome: :dropped)
      CycleAction.create!(human: malau, cycle: cycle, label: "ACTION CONFIEE", category: :deleguee,
                          delegate_to_human: steph)
      CycleAction.create!(human: malau, cycle: cycle, label: "ACTION DE MALAU", category: :ponctuelle)

      gathering.gathering_actions.create!(label: "RELANCER LE MENUISIER", assignees: [steph])
      gathering.gathering_actions.create!(label: "ACTION DEJA COCHEE", assignees: [steph], completed: true)
      AgendaItem.create!(gathering: gathering, author: malau, carrier: steph, title: "POINT PORTE", list: :triage)

      HumanRole.create!(human: steph, role: veille, date: Date.current + 2, phone_holder: true)
      HumanRole.create!(human: steph, role: veille, date: Date.current - 2)
    end

    it "montre au Sourcier ce qui reste à faire, et rien d'autre" do
      sign_in user_steph
      get dashboard_path

      work = inertia.props[:collective]
      expect(work["cycle"]).to include("name" => "Cycle d'automne", "hours" => "4 h")
      expect(work["cycle"]["actions"].pluck("title")).to eq(["ACTION EN COURS"])
      expect(work["cycle"]["delegated"]).to match([a_hash_including("title" => "ACTION CONFIEE", "detail" => "confiée par Malau Accueil")])
      expect(work["gatheringActions"].pluck("title")).to eq(["RELANCER LE MENUISIER"])
      expect(work["points"].pluck("title")).to eq(["POINT PORTE"])
      expect(work["roles"]).to match([a_hash_including("name" => "Veilleur·euse", "phone" => true)])
    end

    it "suit le membre affiché par le sélecteur" do
      sign_in user_steph
      get dashboard_path(human_id: malau.id)

      expect(inertia.props[:collective]["cycle"]["actions"].pluck("title")).to include("ACTION DE MALAU")
      expect(page).not_to include("ACTION EN COURS", "RELANCER LE MENUISIER")
      expect(inertia.props[:collective]["roles"]).to be_empty
    end

    it "ne montre pas ces blocs à un rôle qui n'ouvre pas les cycles" do
      sign_in User.create!(email: "comm-collectif@les4sources.be", password: "password123",
                           human: steph, access_roles: %w[communication])
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:collective]).to be_nil
    end
  end
end
