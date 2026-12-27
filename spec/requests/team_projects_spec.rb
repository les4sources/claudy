require "rails_helper"

# Projets rattachés à un pôle (Michael, 2026-10-19) : la page du pôle liste ses
# projets et permet d'en créer un, déjà rattaché.
RSpec.describe "Projets d'un pôle", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:human) { Human.create!(name: "Malau") }
  let(:user) { User.create!(email: "projets-poles@les4sources.be", password: "password123", human: human) }
  let(:team) { Team.create!(name: "Pôle Espaces verts") }
  before { sign_in user }

  it "montre les projets du pôle et leur avancement sur sa page" do
    project = Project.create!(name: "Poulailler mobile", team: team, human: human)
    bundle = project.bundles.create!(name: "Actions du projet", position: 0)
    Task.create!(name: "Plans", project: project, bundle: bundle, status: Task::STATUS_CLOSED)
    Task.create!(name: "Construire", project: project, bundle: bundle)
    Project.create!(name: "Projet d'un autre pôle", team: Team.create!(name: "Pôle Accueil"), human: human)

    get team_path(team)

    projects = inertia.props[:projects]
    expect(projects["ongoing"].sole).to include("name" => "Poulailler mobile", "doneCount" => 1, "totalCount" => 2)
    expect(projects["upcoming"].sole).to include("name" => "Construire", "project" => "Poulailler mobile")
    expect(inertia.props[:urls]["newProject"]).to eq(new_project_path(team_id: team.id))
  end

  it "préremplit le pôle et le porteur quand on crée un projet depuis le pôle" do
    get new_project_path(team_id: team.id)

    expect_inertia.to render_component("projects/new")
    expect(inertia.props[:project]).to include("teamId" => team.id.to_s, "humanId" => human.id.to_s, "status" => "active")
    expect(inertia.props[:teams]).to include("value" => team.id.to_s, "label" => "Pôle Espaces verts")
  end

  it "crée le projet dans son pôle" do
    post projects_path, params: { project: { name: "Mare", team_id: team.id, human_id: human.id, status: "active" } }

    project = Project.find_by!(name: "Mare")
    expect(project.team).to eq(team)
    expect(response).to redirect_to(project_path(project))
  end

  it "refuse un projet sans pôle" do
    post projects_path, params: { project: { name: "Orphelin", human_id: human.id } }

    expect(Project.find_by(name: "Orphelin")).to be_nil
    expect(response).to redirect_to(new_project_path)
    follow_redirect!
    expect(inertia.props[:errors]).to have_key("team")
  end

  it "range la liste des projets par pôle, les projets sans pôle à la fin" do
    Project.create!(name: "Mare", team: team, human: human)
    sans_pole = Project.new(name: "Ancien projet", human: human)
    sans_pole.save!(validate: false)

    get projects_path

    groups = inertia.props[:groups].map { |group| [group["name"], group["projects"].pluck("name")] }
    expect(groups).to eq([["Pôle Espaces verts", ["Mare"]], [nil, ["Ancien projet"]]])
  end
end
