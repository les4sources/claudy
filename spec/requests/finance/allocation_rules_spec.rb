require "rails_helper"
require Rails.root.join("spec/support/finance_builders")
require Rails.root.join("spec/support/queue_helpers")

RSpec.describe "Finances > Rapprochement assisté", type: :request do
  include FinanceBuilders
  include QueueHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:bank_account) { build_general_account(code: "550000", name: "Banque") }
  let!(:energie) { build_general_account(code: "612000", name: "Énergie", klass: 6, nature: "expense") }
  let!(:cash_account) { build_cash_account(entity, bank_account) }
  let!(:technique) { Team.create!(name: "Pôle Technique", kind: "economic") }

  before { sign_in user }

  describe "les règles" do
    it "crée une règle et recalcule les suggestions dans la foulée" do
      entry = build_cash_entry(cash_account, amount_cents: -12_000, label: "Facture")
      entry.update!(counterparty_name: "ENGIE")

      expect {
        post finance_allocation_rules_path,
             params: { allocation_rule: { label: "Énergie", counterparty_name_contains: "ENGIE",
                                          general_account_id: energie.id, legal_entity_id: entity.id,
                                          team_id: technique.id, confidence: 90, position: 1 } }
      }.to change { AllocationSuggestion.count }.by(1)
    end

    it "refuse une règle sans critère plutôt que d'en créer une qui matche tout" do
      expect {
        post finance_allocation_rules_path,
             params: { allocation_rule: { label: "Fourre-tout", general_account_id: energie.id,
                                          legal_entity_id: entity.id } }
      }.not_to change { AllocationRule.count }

      expect(response).to redirect_to(new_finance_allocation_rule_path)
      follow_redirect!
      expect(inertia.props[:errors]["base"]).to include("s'appliquerait à tout")
    end

    # Issue #392 — le formulaire propose le compte de trésorerie, la liste l'affiche.
    it "limite une règle à un compte de trésorerie et l'affiche dans la liste" do
      beobank = build_cash_account(entity, bank_account, name: "Beobank SRL")

      get new_finance_allocation_rule_path
      expect(inertia.props[:cashAccounts]).to include("value" => beobank.id.to_s, "label" => "Beobank SRL")

      post finance_allocation_rules_path,
           params: { allocation_rule: { label: "Domiciliations SRL", communication_contains: "DOMICILIATION",
                                        cash_account_id: beobank.id, general_account_id: energie.id,
                                        legal_entity_id: entity.id, position: 1 } }

      expect(AllocationRule.find_by(label: "Domiciliations SRL").cash_account).to eq(beobank)

      get finance_allocation_rules_path
      expect_inertia.to render_component("finance/allocation_rules/index")
      expect(inertia.props[:rules].sole["criteria"]).to eq(["communication contient « DOMICILIATION »", "compte Beobank SRL"])
    end

    # Corriger une règle refait ses propositions en attente : celle qu'elle ne
    # justifie plus disparaît, la nouvelle apparaît. Une règle passe avant Jev.
    it "refait ses suggestions en attente quand on corrige ses critères" do
      engie = build_cash_entry(cash_account, amount_cents: -12_000, label: "Facture")
      engie.update!(counterparty_name: "ENGIE")
      luminus = build_cash_entry(cash_account, amount_cents: -9_000, label: "Facture")
      luminus.update!(counterparty_name: "LUMINUS")
      jev = AllocationSuggestion.create!(cash_entry: luminus, general_account: bank_account, legal_entity: entity,
                                         amount_cents: -9_000, confidence: 90, source: "jev", rationale: "Jev")
      regle = AllocationRule.create!(label: "Énergie", counterparty_name_contains: "ENGIE", general_account: energie,
                                     legal_entity: entity, position: 1)
      Finance::SuggestAllocations.new(cash_entries: [engie]).run!

      patch finance_allocation_rule_path(regle), params: { allocation_rule: { counterparty_name_contains: "LUMINUS" } }

      expect(AllocationSuggestion.pending.where(allocation_rule: regle).pluck(:cash_entry_id)).to eq([luminus.id])
      expect(AllocationSuggestion.find_by(id: jev.id)).to be_nil
    end

    # Combien de lignes un seuil touchera se dit AVANT de l'appliquer.
    it "donne la confiance de chaque proposition qui attend, règle par règle" do
      engie = build_cash_entry(cash_account, amount_cents: -12_000, label: "Facture")
      engie.update!(counterparty_name: "ENGIE")
      regle = AllocationRule.create!(label: "Énergie", counterparty_name_contains: "ENGIE", general_account: energie,
                                     legal_entity: entity, position: 1, confidence: 90)
      muette = AllocationRule.create!(label: "Loyer", counterparty_name_contains: "LOYER", general_account: energie,
                                      legal_entity: entity, position: 2)
      Finance::SuggestAllocations.new(cash_entries: [engie]).run!

      get finance_allocation_rules_path

      attentes = inertia.props[:rules].to_h { |rule| [rule["id"], rule["waiting"]] }
      expect(attentes).to eq(regle.id => [90], muette.id => [])
      expect(inertia.props[:pendingCount]).to eq(1)
    end

    # Un compte désactivé depuis reste lisible sur la règle qui le porte.
    it "garde dans la liste le compte déjà posé, même désactivé" do
      regle = AllocationRule.create!(label: "Énergie", counterparty_name_contains: "ENGIE", general_account: energie,
                                     legal_entity: entity, position: 1, min_amount_cents: 1_250)
      energie.update!(active: false)

      get edit_finance_allocation_rule_path(regle)

      expect(inertia.props[:accounts]).to include("value" => energie.id.to_s, "label" => "612000 Énergie")
      expect(inertia.props[:rule]).to include("minAmountCents" => 1_250, "maxAmountCents" => nil)
    end
  end

  # Issue #289 — l'écran existait sans porte d'entrée. La sous-navigation
  # Comptabilité doit le lister, et le marquer actif quand on y est.
  describe "la place dans la navigation" do
    it "marque l'entrée active sur l'écran des règles" do
      get finance_allocation_rules_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to match(/Règles d(?:&#39;|')affectation/)
      expect(response.body).to match(%r{<a[^>]+class="[^"]*bg-teal-100 font-medium[^"]*"[^>]*href="#{Regexp.escape(finance_allocation_rules_path)}"|<a[^>]+href="#{Regexp.escape(finance_allocation_rules_path)}"[^>]*class="[^"]*bg-teal-100 font-medium[^"]*"})
    end
  end

  describe "l'acceptation" do
    let!(:rule) do
      AllocationRule.create!(label: "Énergie", general_account: energie, legal_entity: entity,
                             team: technique, position: 1, counterparty_name_contains: "ENGIE",
                             confidence: 90)
    end
    let!(:entry) do
      e = build_cash_entry(cash_account, amount_cents: -12_000, label: "Facture")
      e.update!(counterparty_name: "ENGIE")
      e
    end

    it "affiche la suggestion avec son motif sur l'écran à affecter" do
      get finance_unallocated_cash_entries_path

      expect(ligne_de_file(entry)["suggestion"]["rationale"]).to include("Énergie")
    end

    it "accepte une suggestion et affecte la ligne" do
      Finance::SuggestAllocations.new.run!
      suggestion = AllocationSuggestion.last

      expect {
        patch finance_allocation_suggestion_path(suggestion, decision: "accept")
      }.to change { CashAllocation.count }.by(1)

      expect(entry.reload.status).to eq("allocated")
    end

    it "refuse une suggestion et le compte sur la règle" do
      Finance::SuggestAllocations.new.run!
      suggestion = AllocationSuggestion.last

      expect {
        patch finance_allocation_suggestion_path(suggestion, decision: "reject")
      }.to change { rule.reload.rejected_count }.by(1)

      expect(suggestion.reload.status).to eq("rejected")
      expect(CashAllocation.count).to eq(0)
    end

    # Depuis la file, la décision répond en place (Michael, 2026-09-30) : seule
    # la ligne touchée se redemande.
    describe "depuis la file" do
      let(:depuis_la_file) { venant_de(finance_unallocated_cash_entries_path) }

      it "retire la ligne quand la suggestion acceptée l'affecte entièrement" do
        Finance::SuggestAllocations.new.run!
        suggestion = AllocationSuggestion.last

        patch finance_allocation_suggestion_path(suggestion, decision: "accept"), headers: depuis_la_file

        expect(response).to redirect_to(finance_unallocated_cash_entries_path)
        expect(ligne_touchee).to eq("id" => entry.id, "error" => nil, "line" => nil)
      end

      it "redessine la ligne, sans la suggestion refusée" do
        Finance::SuggestAllocations.new.run!
        suggestion = AllocationSuggestion.last

        patch finance_allocation_suggestion_path(suggestion, decision: "reject"), headers: depuis_la_file

        expect(ligne_touchee["line"]).to include("id" => entry.id, "suggestion" => nil)
        expect(suggestion.reload.status).to eq("rejected")
      end
    end

    # Il n'existe pas d'acceptation « toutes règles confondues » : c'est le geste
    # par lequel une machine finit par décider à notre place.
    it "exige une règle pour l'acceptation en masse" do
      Finance::SuggestAllocations.new.run!

      expect {
        post bulk_finance_allocation_suggestions_path, params: { confidence: 0 }
      }.not_to change { CashAllocation.count }

      follow_redirect!
      expect(flash[:alert]).to include("toutes règles confondues")
    end

    it "refuse de retraiter une suggestion déjà décidée" do
      Finance::SuggestAllocations.new.run!
      suggestion = AllocationSuggestion.last
      patch finance_allocation_suggestion_path(suggestion, decision: "accept")

      expect {
        patch finance_allocation_suggestion_path(suggestion, decision: "reject")
      }.not_to change { rule.reload.rejected_count }

      expect(suggestion.reload.status).to eq("accepted")
    end

    it "accepte en masse au-dessus du seuil, et pas en dessous" do
      Finance::SuggestAllocations.new.run!

      expect {
        post bulk_finance_allocation_suggestions_path,
             params: { allocation_rule_id: rule.id, confidence: 95 }
      }.not_to change { CashAllocation.count }

      expect {
        post bulk_finance_allocation_suggestions_path,
             params: { allocation_rule_id: rule.id, confidence: 80 }
      }.to change { CashAllocation.count }.by(1)
    end
  end

  describe "le contrôle croisé" do
    it "montre les deux mesures et ce qui reste à affecter" do
      build_cash_entry(cash_account, amount_cents: 50_000, label: "Virement client", entry_date: Date.current)

      get finance_cross_check_path(month: Date.current.strftime("%Y-%m"))

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("finance/cross_check/index")
      expect(inertia.props).to include(journalCents: 0, deltaCents: 0)
      expect(inertia.props[:pending]).to include("count" => 1, "cents" => 50_000)
    end
  end
end
