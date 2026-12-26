require "rails_helper"
require Rails.root.join("spec/support/cycle_page_helpers")

# Une action cochée (barrée) reste visible sur la page du membre, même une fois
# archivée, dans le cycle en cours comme dans les cycles précédents : on les
# relit en fin de cycle (Michael, 2026-12-09).
RSpec.describe "Actions de cycle — les barrées restent visibles", type: :request do
  include Devise::Test::IntegrationHelpers
  include CyclePageHelpers

  let(:user)  { User.create!(email: "agent-barrees@les4sources.be", password: "password123") }
  let(:human) { Human.create!(name: "Chloé", cycle_active: true, roles_enabled: true) }
  let!(:previous_cycle) do
    Cycle.create!(name: "Cycle d'avant", start_date: Date.current - 60, end_date: Date.current - 11)
  end
  let!(:cycle) do
    Cycle.create!(name: "Cycle en cours", start_date: Date.current - 10, end_date: Date.current + 30)
  end

  def action(**attrs)
    CycleAction.create!({ human: human, cycle: cycle, label: "Action", category: :ponctuelle, hours: 2 }.merge(attrs))
  end

  # « Déjà tranchées dans ce cycle », en bas de la page.
  def settled_rows(cycle) = member_page(human, cycle)[:settled]

  before { sign_in user }

  it "garde dans la liste une action qu'on vient de cocher" do
    a = action(label: "Tailler la haie")
    patch toggle_completed_cycle_action_path(a)

    expect(live_row(member_page(human, cycle), a)).to include("label" => "Tailler la haie", "completed" => true)
  end

  it "montre, faite, une action cochée puis archivée dans le cycle en cours" do
    a = action(label: "Tailler la haie", completed: true)
    a.archive!

    expect(settled_rows(cycle).sole).to include("label" => "Tailler la haie", "done" => true,
                                                "back" => { "label" => "Remettre", "url" => unarchive_cycle_action_path(a) })
  end

  it "la montre aussi sur un cycle précédent" do
    action(cycle: previous_cycle, label: "Rentrer le foin", completed: true).archive!

    expect(settled_rows(previous_cycle).sole["label"]).to eq("Rentrer le foin")
  end

  it "la montre sur un cycle clos, en lecture seule" do
    action(cycle: previous_cycle, label: "Rentrer le foin", completed: true).archive!
    previous_cycle.update!(closed_at: Time.current)

    props = member_page(human, previous_cycle)
    expect(props[:settled].sole["label"]).to eq("Rentrer le foin")
    expect(props[:readonly]).to be(true)
  end

  it "archiver depuis la liste la fait passer dans « Déjà tranchées »" do
    a = action(label: "Tailler la haie", completed: true)
    patch archive_cycle_action_path(a)

    props = member_page(human, cycle)
    expect(live_row(props, a)).to be_nil
    expect(props[:settled].pluck("id")).to eq([a.id])
  end

  it "« Archiver les cochées » les garde visibles plus bas" do
    a = action(label: "Tailler la haie", completed: true)
    patch archive_completed_cycle_actions_path(human_id: human.id, cycle_id: cycle.id)
    follow_redirect!
    expect(inertia.props[:settled].pluck("id")).to eq([a.id])
    expect(a.reload).to be_archived
  end

  it "« Remettre » la ramène dans la liste du cycle" do
    a = action(label: "Tailler la haie", completed: true)
    a.archive!
    patch unarchive_cycle_action_path(a)
    follow_redirect!
    expect(live_row(inertia.props, a)).to be_present
    expect(inertia.props[:settled]).to be_empty
  end
end
