require "rails_helper"

# Epic #239, phase 1 — Paramètres > Pôles : CRUD complet et membres.
RSpec.describe "Paramètres > Pôles", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "admin-poles@les4sources.be", password: "password123") }
  before { sign_in user }

  describe "GET /teams" do
    it "vit dans la sous-navigation Paramètres, plus dans Projets" do
      Team.create!(name: "Accueil")

      get teams_path

      expect_inertia.to render_component("teams/index")
      expect(response.body).to include("subnav-settings")
      expect(response.body).not_to include("subnav-projects")
    end

    it "liste type, code analytique, référent·e·s et membres" do
      team = Team.create!(name: "Accueil", kind: "economic", analytic_code: "ACC")
      TeamMembership.create!(team: team, human: Human.create!(name: "Malau"), role: "referent")
      TeamMembership.create!(team: team, human: Human.create!(name: "Sébastien"), role: "member")

      get teams_path

      row = inertia.props[:teams].sole
      expect(row).to include("name" => "Accueil", "kind" => "Pôle économique", "analyticCode" => "ACC", "referents" => ["Malau"],
                             "editUrl" => edit_team_path(team))
      expect(row["people"].pluck("name")).to eq(%w[Malau Sébastien])
    end

    it "range chaque pôle enfant juste sous son parent" do
      parent = Team.create!(name: "Zèbre") # dernier par ordre alphabétique
      Team.create!(name: "Alpaga", parent: parent)
      Team.create!(name: "Bison")

      get teams_path

      expect(inertia.props[:teams].map { |team| team.values_at("name", "parent") }).to eq([["Bison", nil], ["Zèbre", nil], %w[Alpaga Zèbre]])
    end
  end

  describe "le formulaire" do
    def parents = inertia.props[:parents].pluck("label")

    it "propose les types et les parents, sans membres tant que le pôle n'existe pas" do
      Team.create!(name: "Accueil")

      get new_team_path

      expect_inertia.to render_component("teams/new")
      expect(inertia.props[:kinds].pluck("label")).to include("Pôle économique", "Service support")
      expect(parents).to eq(["Accueil"])
      expect(inertia.props[:members]).to be_nil
    end

    it "ne propose que des pôles racines comme parent, jamais le pôle lui-même" do
      parent = Team.create!(name: "Accueil")
      Team.create!(name: "Bar", parent: parent)

      get edit_team_path(Team.create!(name: "Cuisine"))

      expect(parents).to eq(["Accueil"])
    end

    it "enregistre type, parent et code analytique" do
      parent = Team.create!(name: "Accueil")

      post teams_path, params: { team: { name: "Bar", kind: "analytic", parent_id: parent.id, analytic_code: "BAR" } }

      bar = Team.find_by(name: "Bar")
      expect(response).to redirect_to(team_path(bar))
      expect(bar).to have_attributes(kind: "analytic", parent: parent, analytic_code: "BAR")
    end

    it "accepte plusieurs pôles non classés et sans code" do
      %w[Bar Verger].each { |name| post teams_path, params: { team: { name: name, kind: "", parent_id: "", analytic_code: "" } } }

      expect(Team.order(:name).pluck(:name, :kind, :analytic_code)).to eq([["Bar", nil, nil], ["Verger", nil, nil]])
    end

    it "dit sous le champ ce qui bloque" do
      team = Team.create!(name: "Accueil")
      Team.create!(name: "Bar")

      patch team_path(team), params: { team: { name: "Bar" } }

      expect(response).to redirect_to(edit_team_path(team))
      follow_redirect!
      expect(inertia.props[:errors]).to have_key("name")
      expect(team.reload.name).to eq("Accueil")
    end

    it "supprime un pôle en douceur" do
      team = Team.create!(name: "Accueil")

      delete team_path(team)

      expect(response).to redirect_to(teams_path)
      expect(Team.exists?(team.id)).to be(false)
      expect(Team.with_deleted { Team.exists?(team.id) }).to be(true)
    end
  end

  describe "un membre passé inactif" do
    it "ne casse ni la liste des pôles ni l'édition, et n'y apparaît plus" do
      team = Team.create!(name: "Accueil")
      partie = Human.create!(name: "Ancienne Membre")
      TeamMembership.create!(team: team, human: partie, role: "referent")
      partie.update!(status: "inactive")

      get teams_path
      expect(inertia.props[:teams].sole).to include("referents" => [], "people" => [])

      get edit_team_path(team)
      expect(inertia.props[:members]["list"]).to eq([])
    end
  end

  describe "le bloc Membres" do
    let!(:team) { Team.create!(name: "Accueil") }
    let!(:malau) { Human.create!(name: "Malau") }

    def add(role: "member") = post(team_memberships_path(team), params: { team_membership: { human_id: malau.id, role: role } })

    it "propose les personnes qu'on peut encore ajouter" do
      get edit_team_path(team)
      expect(inertia.props[:members]).to include("list" => [], "addable" => [{ "value" => malau.id.to_s, "label" => "Malau" }])

      add
      get edit_team_path(team)
      expect(inertia.props[:members]["addable"]).to eq([])
      expect(inertia.props[:members]["list"].sole).to include("role" => "member", "person" => a_hash_including("name" => "Malau"))
    end

    it "ajoute un membre et revient à l'écran du pôle" do
      expect { add(role: "referent") }.to change(TeamMembership, :count).by(1)

      expect(response).to redirect_to(edit_team_path(team))
      expect(team.team_memberships.first.role).to eq("referent")
    end

    it "refuse quelqu'un qui est déjà membre, avec une erreur" do
      add

      expect { add }.not_to change(TeamMembership, :count)
      follow_redirect!
      expect(inertia.props[:errors]).to have_key("humanId")
    end

    it "change le rôle d'un membre" do
      membership = TeamMembership.create!(team: team, human: malau, role: "member")

      patch team_membership_path(team, membership), params: { team_membership: { role: "referent" } }

      expect(response).to redirect_to(edit_team_path(team))
      expect(membership.reload.role).to eq("referent")
    end

    it "retire un membre en douceur, et le reprend s'il revient" do
      membership = TeamMembership.create!(team: team, human: malau, role: "referent")

      delete team_membership_path(team, membership)
      expect(TeamMembership.count).to eq(0)
      expect(TeamMembership.with_deleted { TeamMembership.count }).to eq(1)

      add
      expect(team.team_memberships.sole).to have_attributes(id: membership.id, role: "member")
    end
  end

  it "exige une session" do
    sign_out user

    get teams_path

    expect(response).to redirect_to(new_user_session_path)
  end
end
