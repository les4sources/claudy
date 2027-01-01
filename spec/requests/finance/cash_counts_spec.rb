require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Epic #243, phase 3 — l'écran de comptage, la liste et le rappel des 7 jours.
RSpec.describe "Comptabilité > Caisse — le comptage", type: :request do
  include_context "en décembre 2026"

  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "caisse@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let(:caisse_compte) { build_general_account(code: "570000", name: "Caisse") }
  let(:recettes) { build_general_account(code: "700300", name: "Bar", klass: 7, nature: "revenue") }
  let!(:ecarts) do
    build_general_account(code: GeneralAccount::CASH_DIFFERENCE_CODE, name: "Écarts de caisse",
                          klass: 6, nature: "expense")
  end
  let!(:caisse) { build_cash_account(entity, caisse_compte, name: "Caisse du domaine", kind: "cash") }
  let!(:motif_bar) do
    CashMotif.create!(label: "Bar", direction: "in", general_account: recettes,
                      legal_entity: entity, position: 1)
  end

  before { sign_in user }

  def encaisse(cents, day: Date.current)
    Finance::RecordCashLine.new(cash_account: caisse, motif: motif_bar, entry_date: day,
                                label: "Recette du bar", amount_cents: cents).run!
  end

  describe "GET /finance/cash/counts/new" do
    it "montre la grille, le solde théorique et la sous-navigation" do
      encaisse(13_000)

      get new_finance_cash_count_path

      expect_inertia.to render_component("finance/cash_counts/new")
      expect(inertia.props[:notes].map { |unit| unit["label"] }).to eq(["500 €", "200 €", "100 €", "50 €", "20 €", "10 €", "5 €"])
      expect(inertia.props[:coins].size).to eq(8)
      expect(inertia.props[:expectedCents]).to eq(13_000)
      # L'entrée « Caisse » de la sous-navigation reste active sur le comptage.
      expect(current_subnav_label(:accounting)).to eq("Caisse")
    end

    it "lit le solde théorique de la date comptée" do
      encaisse(13_000)

      get new_finance_cash_count_path(counted_on: (Date.current - 1).iso8601)

      expect(inertia.props[:count]["countedOn"]).to eq((Date.current - 1).iso8601)
      expect(inertia.props[:expectedCents]).to eq(0)
    end
  end

  describe "POST /finance/cash/counts" do
    before { encaisse(13_000) }

    it "valide une caisse juste et la range dans la liste" do
      expect {
        post finance_cash_counts_path,
             params: { cash_count: { counted_on: Date.current.to_s,
                                     denominations: { "50.00" => "2", "20.00" => "1", "10.00" => "1" } } }
      }.to change { CashCount.validated.count }.by(1)

      expect(response).to redirect_to(finance_cash_counts_path)
      follow_redirect!
      expect(inertia.props[:counts].sole).to include("differenceCents" => 0, "draft" => false)
    end

    it "renvoie à la feuille du mois quand on part chercher l'origine" do
      post finance_cash_counts_path,
           params: { cash_count: { counted_on: Date.current.to_s,
                                   denominations: { "50.00" => "2" },
                                   comment: "Un retrait non noté ?", resolution: "investigate" } }

      expect(CashCount.last).to be_draft
      expect(response).to redirect_to(finance_cash_sheet_path(month: Date.current.strftime("%Y-%m"),
                                                              cash_account_id: caisse.id))
    end

    it "écrit l'ajustement quand on assume l'écart" do
      expect {
        post finance_cash_counts_path,
             params: { cash_count: { counted_on: Date.current.to_s,
                                     denominations: { "50.00" => "2" },
                                     comment: "Introuvable.", resolution: "unexplained" } }
      }.to change { CashEntry.count }.by(1)

      expect(CashCount.last.adjustment_cash_entry.amount_cents).to eq(-3_000)
    end

    it "refuse un écart sans issue et ramène au formulaire avec la raison" do
      expect {
        post finance_cash_counts_path,
             params: { cash_count: { counted_on: Date.current.to_s,
                                     denominations: { "50.00" => "2" }, comment: "Il manque 30 €" } }
      }.not_to change { CashCount.count }

      expect(response).to redirect_to(new_finance_cash_count_path(counted_on: Date.current.to_s))
      follow_redirect!
      expect(inertia.props[:errors]["base"]).to be_present
    end

    it "refuse un écart sans commentaire" do
      expect {
        post finance_cash_counts_path,
             params: { cash_count: { counted_on: Date.current.to_s,
                                     denominations: { "50.00" => "2" }, resolution: "unexplained" } }
      }.not_to change { CashCount.count }

      follow_redirect!
      expect(inertia.props[:errors]["comment"]).to eq("est obligatoire quand la caisse ne tombe pas juste")
    end

    it "retient qui a compté" do
      post finance_cash_counts_path,
           params: { cash_count: { counted_on: Date.current.to_s,
                                   denominations: { "50.00" => "2", "20.00" => "1", "10.00" => "1" } } }

      expect(CashCount.last.counted_by).to eq(user)
    end
  end

  describe "un comptage validé" do
    let!(:count) do
      encaisse(13_000)
      Finance::RecordCashCount.new(cash_account: caisse, counted_on: Date.current,
                                   denominations: { "50.00" => 2 }, comment: "Introuvable.",
                                   resolution: "unexplained").run!
    end

    it "ne se rouvre pas" do
      get edit_finance_cash_count_path(count)

      expect(response).to redirect_to(finance_cash_counts_path)
    end

    it "apparaît dans la liste avec son écart, son commentaire et son écriture" do
      get finance_cash_counts_path

      expect_inertia.to render_component("finance/cash_counts/index")
      expect(inertia.props[:counts].sole).to include(
        "differenceCents" => -3_000, "comment" => "Introuvable.", "resolution" => "Écart inexpliqué, ajusté",
        "urls" => { "adjustment" => finance_cash_entry_path(count.adjustment_cash_entry), "edit" => nil }
      )
    end
  end

  describe "un brouillon" do
    let!(:brouillon) do
      encaisse(13_000)
      Finance::RecordCashCount.new(cash_account: caisse, counted_on: Date.current,
                                   denominations: { "50.00" => 2 }, comment: "À chercher",
                                   resolution: "investigate").run!
    end

    it "se rouvre avec ses quantités déjà tapées" do
      get edit_finance_cash_count_path(brouillon)

      expect_inertia.to render_component("finance/cash_counts/edit")
      expect(inertia.props[:count]).to include("quantities" => [{ "key" => "50.00", "quantity" => "2" }],
                                               "comment" => "À chercher", "resolution" => "investigate")
    end

    it "se valide sur un second comptage" do
      patch finance_cash_count_path(brouillon),
            params: { cash_count: { counted_on: Date.current.to_s,
                                    denominations: { "50.00" => "2", "20.00" => "1", "10.00" => "1" } } }

      expect(brouillon.reload).to be_validated
      expect(brouillon.difference_cents).to eq(0)
      expect(response).to redirect_to(finance_cash_counts_path)
    end
  end

  describe "la feuille de caisse" do
    it "propose de compter la caisse" do
      get finance_cash_sheet_path

      expect(inertia.props[:sheet]["urls"]).to include("count" => new_finance_cash_count_path, "counts" => finance_cash_counts_path)
    end
  end
end
