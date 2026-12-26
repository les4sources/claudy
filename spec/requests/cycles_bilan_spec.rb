require "rails_helper"
require Rails.root.join("spec/support/cycle_page_helpers")

# Épic cycles — bilan, page membre par cycle, clôture.
RSpec.describe "Cycles — bilan et clôture", type: :request do
  include Devise::Test::IntegrationHelpers
  include CyclePageHelpers

  let(:user) { User.create!(email: "agent-cycles@les4sources.be", password: "password123") }
  let(:human) { Human.create!(name: "Chloé", cycle_active: true, roles_enabled: true) }
  let!(:cycle) { Cycle.create!(name: "Cycle printemps", start_date: Date.current - 60, end_date: Date.current - 10) }
  let!(:next_cycle) { Cycle.create!(name: "Cycle été", start_date: Date.current + 5, end_date: Date.current + 60) }

  before { sign_in user }

  it "GET /cycles/:id montre le bilan par membre" do
    CycleAction.create!(human: human, cycle: cycle, label: "Tondre", hours: 2, category: :ponctuelle, completed: true)
    CycleAction.create!(human: human, cycle: cycle, label: "Peindre", hours: 4, category: :ponctuelle, outcome: :deferred)
    get cycle_path(cycle)
    expect_inertia.to render_component("cycles/show")
    expect(inertia.props[:cycle]).to include("name" => "Cycle printemps", "closingUrl" => closing_cycle_path(cycle))
    expect(inertia.props[:totals]).to include("planned" => 6.0, "done" => 2.0, "deferred" => 4.0)
    member = inertia.props[:members].find { |row| row["id"] == human.id }
    expect(member["done"].pluck("label")).to eq(["Tondre"])
    expect(member["deferred"].pluck("label")).to eq(["Peindre"])
  end

  it "la page membre est scopée au cycle demandé" do
    CycleAction.create!(human: human, cycle: cycle, label: "Action ancienne", category: :ponctuelle)
    CycleAction.create!(human: human, cycle: next_cycle, label: "Action future", category: :ponctuelle)

    expect(live_rows(member_page(human, cycle)).pluck("label")).to eq(["Action ancienne"])
    expect(live_rows(member_page(human, next_cycle)).pluck("label")).to eq(["Action future"])
  end

  it "sans paramètre, la page membre ouvre le dernier cycle passé encore ouvert" do
    get organisation_member_path(human.id)
    expect(inertia.props[:cycle]).to include("name" => "Cycle printemps", "status" => { "kind" => "todo", "label" => "Terminé, à clôturer" })
  end

  it "la création d'une action tombe dans le cycle affiché" do
    post cycle_actions_path, params: { cycle_action: { human_id: human.id, cycle_id: next_cycle.id, label: "Nouvelle", category: "ponctuelle" } }
    expect(CycleAction.last.cycle).to eq(next_cycle)
  end

  it "PATCH defer_next crée la copie et l'annulation la retire" do
    action = CycleAction.create!(human: human, cycle: cycle, label: "À passer", category: :ponctuelle)
    patch defer_next_cycle_action_path(action)
    expect(response).to redirect_to(organisation_member_path(human.id, cycle_id: cycle.id))
    expect(action.reload).to be_outcome_deferred
    expect(next_cycle.cycle_actions.count).to eq(1)

    patch undo_defer_next_cycle_action_path(action)
    expect(action.reload.outcome).to be_nil
    expect(next_cycle.cycle_actions.count).to eq(0)
  end

  it "PATCH defer_next sans cycle suivant renvoie l'alerte" do
    next_cycle.soft_delete!(validate: false)
    action = CycleAction.create!(human: human, cycle: cycle, label: "Bloquée", category: :ponctuelle)
    patch defer_next_cycle_action_path(action)
    expect(flash[:alert]).to include("Aucun cycle suivant")
    expect(action.reload.outcome).to be_nil
  end

  it "archiver une action non cochée la marque abandonnée" do
    action = CycleAction.create!(human: human, cycle: cycle, label: "Laissée", category: :ponctuelle)
    patch archive_cycle_action_path(action)
    expect(action.reload).to be_archived
    expect(action).to be_outcome_dropped
  end

  it "GET /cycles/:id/closing puis POST close ferme le cycle" do
    CycleAction.create!(human: human, cycle: cycle, label: "Rituel", category: :rituelle)
    get closing_cycle_path(cycle)
    expect_inertia.to render_component("cycles/closing")
    expect(inertia.props[:pendingCount]).to eq(1)
    expect(inertia.props[:members].sole["pending"].sole).to include("label" => "Rituel", "defaultOutcome" => "recréée dans le suivant")

    post close_cycle_path(cycle)
    expect(response).to redirect_to(cycle_path(cycle))
    expect(cycle.reload).to be_closed
    expect(next_cycle.cycle_actions.where(label: "Rituel").count).to eq(1)
  end

  it "un cycle clos refuse les mutations et s'affiche en lecture seule" do
    action = CycleAction.create!(human: human, cycle: cycle, label: "Figée", category: :ponctuelle)
    cycle.update!(closed_at: Time.current)

    props = member_page(human, cycle)
    expect(props).to include(readonly: true, load: nil)
    expect(props[:report]).to include("planned" => 0)

    patch toggle_completed_cycle_action_path(action)
    expect(action.reload).not_to be_completed

    post cycle_actions_path, params: { cycle_action: { human_id: human.id, cycle_id: cycle.id, label: "Refusée", category: "ponctuelle" } }
    expect(CycleAction.where(label: "Refusée")).to be_empty
  end

  it "un cycle qui contient des actions ne se supprime pas" do
    CycleAction.create!(human: human, cycle: cycle, label: "Ancre", category: :ponctuelle)
    delete cycle_path(cycle)
    expect(cycle.reload.deleted_at).to be_nil
    expect(flash[:alert]).to include("contient des actions")
  end

  it "la vue d'ensemble ne compte que le cycle de référence" do
    CycleAction.create!(human: human, cycle: cycle, label: "Comptée", hours: 5, category: :ponctuelle)
    CycleAction.create!(human: human, cycle: next_cycle, label: "Pas comptée", hours: 7, category: :ponctuelle)
    get organisation_path
    expect_inertia.to render_component("organisation/index")
    expect(inertia.props[:cycle]["name"]).to eq("Cycle printemps")
    expect(inertia.props[:team]["engaged"]).to eq(5.0)
  end

  it "« Fait », « Suivant » et « Archiver » tranchent depuis la clôture" do
    done, moved, dropped = %w[Finie Remise Laissée].map { |label| CycleAction.create!(human: human, cycle: cycle, label: label, category: :ponctuelle) }
    { done => "done", moved => "next", dropped => "drop" }.each do |action, outcome|
      patch settle_cycle_action_path(action), params: { as: outcome }
      expect(response).to redirect_to(closing_cycle_path(cycle))
    end

    follow_redirect!
    expect(inertia.props[:pendingCount]).to eq(0)
    expect(done.reload).to be_completed
    expect(moved.reload).to be_outcome_deferred
    expect(dropped.reload).to be_outcome_dropped
  end

  it "crée un cycle, et garde les refus sous leur champ" do
    post cycles_path, params: { cycle: { name: "Automne", start_date: Date.current + 70, end_date: Date.current + 100 } }
    expect(response).to redirect_to(cycles_path)
    follow_redirect!
    expect(inertia.props[:cycles].pluck("name")).to include("Automne")

    post cycles_path, params: { cycle: { name: "", start_date: Date.current, end_date: Date.current } }
    follow_redirect!
    expect_inertia.to render_component("cycles/new")
    expect(inertia.props[:errors]).to have_key("name")
  end

  it "réordonne une catégorie, action venue d'ailleurs comprise" do
    first, second = %w[Une Deux].map { |label| CycleAction.create!(human: human, cycle: cycle, label: label, category: :ponctuelle) }
    guest = CycleAction.create!(human: human, cycle: cycle, label: "Trois", category: :rituelle)

    patch reorder_cycle_actions_path, params: { human_id: human.id, category: "ponctuelle", ids: [second.id, guest.id, first.id] }

    group = member_page(human, cycle)[:groups].find { |row| row["category"] == "ponctuelle" }
    expect(group["actions"].pluck("label")).to eq(%w[Deux Trois Une])
  end

  it "filtre les archives d'un membre par mot, cycle et catégorie" do
    CycleAction.create!(human: human, cycle: cycle, label: "Trier les bâches", category: :ponctuelle).archive!
    CycleAction.create!(human: human, cycle: next_cycle, label: "Ranger la grange", category: :rituelle).archive!

    { {} => 2, { q: "bâches" } => 1, { cycle_id: next_cycle.id } => 1, { category: "rituelle" } => 1, { q: "100%" } => 0 }.each do |filters, count|
      get organisation_member_archives_path(human.id, filters)
      expect(inertia.props[:actions].size).to eq(count), filters.inspect
    end
    expect(inertia.props[:archivesCount]).to eq(2)
  end
end
