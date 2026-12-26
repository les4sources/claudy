require "rails_helper"
require Rails.root.join("spec/support/cycle_page_helpers")

# Epic #330, phase 1 — l'activité économique.
#
# Une partie du travail d'un membre est une prestation qui RAPPORTE au lieu de
# consommer le temps collectif. Elle gonflait le compteur « Engagées » et
# faussait le ratio de capacité. Elle sort désormais du budget d'heures du cycle,
# tout en restant visible et comptée à part.
RSpec.describe "Actions de cycle — activité économique (epic #330, phase 1)", type: :request do
  include Devise::Test::IntegrationHelpers
  include CyclePageHelpers

  let(:user)  { User.create!(email: "agent-economic@les4sources.be", password: "password123") }
  let(:human) { Human.create!(name: "Chloé", cycle_active: true, roles_enabled: true) }
  let!(:cycle) do
    Cycle.create!(name: "Cycle en cours", start_date: Date.current - 10, end_date: Date.current + 30)
  end

  before { sign_in user }

  def action(**attrs)
    CycleAction.create!({ human: human, cycle: cycle, label: "Action", category: :ponctuelle }.merge(attrs))
  end

  describe "le modèle" do
    it "n'est pas économique par défaut" do
      expect(action).not_to be_economic
    end

    it "se retrouve par ses scopes" do
      eco = action(label: "Prestation", economic: true)
      normale = action(label: "Tondre")

      expect(CycleAction.economic).to contain_exactly(eco)
      expect(CycleAction.non_economic).to contain_exactly(normale)
    end
  end

  describe "PATCH /cycle_actions/:id/toggle_economic" do
    it "bascule le mode, puis le retire" do
      ca = action(hours: 3)

      patch toggle_economic_cycle_action_path(ca)
      expect(response).to redirect_to(organisation_member_path(human.id, cycle_id: cycle.id))
      expect(ca.reload).to be_economic

      patch toggle_economic_cycle_action_path(ca)
      expect(ca.reload).not_to be_economic
    end

    it "exige une session" do
      ca = action
      sign_out user

      patch toggle_economic_cycle_action_path(ca)

      expect(response).to redirect_to(new_user_session_path)
      expect(ca.reload).not_to be_economic
    end
  end

  describe "le bloc de charge de la page membre" do
    # Le cœur de la phase : si l'exclusion saute, ce test tombe.
    it "compte 2 h engagées et 3 h économiques, pas 5 h engagées" do
      action(label: "Tondre", hours: 2)
      action(label: "Chantier participatif", hours: 3, economic: true)

      expect(member_page(human, cycle)[:load]).to include("engaged" => 2.0, "economic" => 3.0)
    end

    it "ne compte aucune heure économique quand il n'y en a pas" do
      action(label: "Tondre", hours: 2)

      expect(member_page(human, cycle)[:load]["economic"]).to eq(0)
    end

    it "sort les heures économiques de la répartition par catégorie" do
      action(label: "Rituel", hours: 4, category: :rituelle)
      action(label: "Prestation rituelle", hours: 6, category: :rituelle, economic: true)

      # 4 h en rituelles, pas 10.
      expect(member_page(human, cycle)[:load]).to include("engaged" => 4.0, "rituals" => 4.0)
    end

    it "marque la ligne de l'action" do
      eco = action(label: "Chantier", hours: 3, economic: true)

      expect(live_row(member_page(human, cycle), eco)["economic"]).to be(true)
    end
  end

  describe "les services de saisie" do
    it "acceptent `economic` à la création" do
      params = ActionController::Parameters.new(
        cycle_action: { label: "Prestation", hours: 3, category: "ponctuelle",
                        human_id: human.id, cycle_id: cycle.id, economic: "1" }
      )
      service = CycleActions::CreateService.new
      expect(service.run(params)).to be(true)
      expect(service.cycle_action).to be_economic
    end

    it "acceptent `economic` à l'édition" do
      ca = action(hours: 3)
      params = ActionController::Parameters.new(cycle_action: { economic: "1" })

      expect(CycleActions::UpdateService.new(cycle_action: ca).run(params)).to be(true)
      expect(ca.reload).to be_economic
    end
  end
end
