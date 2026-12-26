require "rails_helper"
require Rails.root.join("spec/support/cycle_page_helpers")

# Epic #330, phase 4 — l'icône « copier au cycle suivant » sur la page membre.
RSpec.describe "Actions de cycle — copie au cycle suivant (epic #330, phase 4)", type: :request do
  include Devise::Test::IntegrationHelpers
  include CyclePageHelpers

  let(:user)  { User.create!(email: "agent-copie@les4sources.be", password: "password123") }
  let(:human) { Human.create!(name: "Chloé", cycle_active: true, roles_enabled: true) }
  let!(:cycle) do
    Cycle.create!(name: "Cycle en cours", start_date: Date.current - 10, end_date: Date.current + 30)
  end

  def action(**attrs)
    CycleAction.create!({ human: human, cycle: cycle, label: "Action", category: :ponctuelle, hours: 2 }.merge(attrs))
  end

  context "connecté" do
    before { sign_in user }

    context "avec un cycle suivant" do
      let!(:next_cycle) do
        Cycle.create!(name: "Cycle d'après", start_date: Date.current + 31, end_date: Date.current + 60)
      end

      it "copie, puis retire la copie au second clic" do
        a = action

        patch copy_next_cycle_action_path(a)
        expect(flash[:notice]).to eq("Action copiée dans « Cycle d'après ».")
        expect(next_cycle.cycle_actions.where(copied_from_id: a.id).count).to eq(1)
        expect(a.reload.outcome).to be_nil

        patch copy_next_cycle_action_path(a)
        expect(flash[:notice]).to eq("Copie retirée de « Cycle d'après ».")
        expect(CycleAction.where(copied_from_id: a.id)).to be_empty
      end

      it "dit à la page du membre s'il existe une copie, et où" do
        a = action
        props = member_page(human, cycle)
        expect(props[:nextCycle]["name"]).to eq("Cycle d'après")
        expect(live_row(props, a)["copiedTo"]).to be_nil

        CycleActions::CopyService.new(cycle_action: a).run
        expect(live_row(member_page(human, cycle), a)["copiedTo"]).to eq("Cycle d'après")
      end

      it "expose copied_from_id dans l'API" do
        a = action
        CycleActions::CopyService.new(cycle_action: a).run
        copy = a.reload.copy_in_next_cycle
        json = JSON.parse(ApplicationController.render(partial: "api/v1/cycle_actions/cycle_action",
                                                       formats: [:json], locals: { cycle_action: copy }))
        expect(json["copied_from_id"]).to eq(a.id)
      end
    end

    it "sans cycle suivant, dit pourquoi et ne crée rien" do
      patch copy_next_cycle_action_path(action)
      expect(flash[:alert]).to include("Aucun cycle suivant")
      expect(CycleAction.count).to eq(1)
    end
  end

  it "exige l'authentification" do
    a = action
    patch copy_next_cycle_action_path(a)
    expect(response).to redirect_to(new_user_session_path)
    expect(CycleAction.count).to eq(1)
  end
end
