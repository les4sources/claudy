require "rails_helper"

# Une action cochée (barrée) reste visible sur la page du membre, même une fois
# archivée, dans le cycle en cours comme dans les cycles précédents : on les
# relit en fin de cycle (Michael, 2026-12-09).
RSpec.describe "Actions de cycle — les barrées restent visibles", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user)  { User.create!(email: "agent-barrees@les4sources.be", password: "password123") }
  let(:human) { Human.create!(name: "Chloé", cycle_active: true, roles_enabled: true) }
  let!(:previous_cycle) do
    Cycle.create!(name: "Cycle d'avant", start_date: Date.current - 60, end_date: Date.current - 11)
  end
  let!(:cycle) do
    Cycle.create!(name: "Cycle en cours", start_date: Date.current - 10, end_date: Date.current + 30)
  end
  let(:turbo) { { "Accept" => "text/vnd.turbo-stream.html" } }

  def action(**attrs)
    CycleAction.create!({ human: human, cycle: cycle, label: "Action", category: :ponctuelle, hours: 2 }.merge(attrs))
  end

  def settled_section(body)
    Nokogiri::HTML(body).at_css("#settled_actions")
  end

  before { sign_in user }

  it "garde dans la liste une action qu'on vient de cocher" do
    a = action(label: "Tailler la haie")
    patch toggle_completed_cycle_action_path(a), headers: turbo
    expect(response.body).to include("cycle_action_#{a.id}")
    expect(response.body).not_to include(%(turbo-stream action="remove" target="cycle_action_#{a.id}"))

    get organisation_member_path(human.id, cycle_id: cycle.id)
    row = Nokogiri::HTML(response.body).at_css("#cycle_action_#{a.id}")
    expect(row).to be_present
    expect(row.text).to include("Tailler la haie")
    expect(row.at_css(".line-through")).to be_present
  end

  it "montre, barrée, une action cochée puis archivée dans le cycle en cours" do
    a = action(label: "Tailler la haie", completed: true)
    a.archive!

    get organisation_member_path(human.id, cycle_id: cycle.id)
    section = settled_section(response.body)
    expect(section.text).to include("Déjà tranchées dans ce cycle")
    expect(section.text).to include("Tailler la haie")
    expect(section.text).to include("dont 1 faite")
    expect(section.at_css(".line-through").text).to include("Tailler la haie")
    expect(section.text).to include("Remettre")
  end

  it "la montre aussi sur un cycle précédent" do
    a = action(cycle: previous_cycle, label: "Rentrer le foin", completed: true)
    a.archive!

    get organisation_member_path(human.id, cycle_id: previous_cycle.id)
    expect(settled_section(response.body).text).to include("Rentrer le foin")
  end

  it "la montre sur un cycle clos, sans bouton pour la remettre" do
    a = action(cycle: previous_cycle, label: "Rentrer le foin", completed: true)
    a.archive!
    previous_cycle.update!(closed_at: Time.current)

    get organisation_member_path(human.id, cycle_id: previous_cycle.id)
    section = settled_section(response.body)
    expect(section.text).to include("Rentrer le foin")
    expect(section.text).not_to include("Remettre")
  end

  it "archiver depuis la liste la fait passer dans « Déjà tranchées » sans recharger" do
    a = action(label: "Tailler la haie", completed: true)
    patch archive_cycle_action_path(a), headers: turbo
    expect(response.body).to include(%(target="settled_actions"))
    expect(response.body).to include("Tailler la haie")
  end

  it "« Archiver les cochées » les garde visibles plus bas" do
    a = action(label: "Tailler la haie", completed: true)
    patch archive_completed_cycle_actions_path(human_id: human.id, cycle_id: cycle.id)
    follow_redirect!
    expect(settled_section(response.body).text).to include("Tailler la haie")
    expect(a.reload).to be_archived
  end

  it "« Remettre » la ramène dans la liste du cycle" do
    a = action(label: "Tailler la haie", completed: true)
    a.archive!
    patch unarchive_cycle_action_path(a)
    follow_redirect!
    expect(Nokogiri::HTML(response.body).at_css("#cycle_action_#{a.id}")).to be_present
    expect(settled_section(response.body).text).not_to include("Tailler la haie")
  end
end
