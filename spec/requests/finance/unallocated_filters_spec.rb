require "rails_helper"
require Rails.root.join("spec/support/finance_builders")
require Rails.root.join("spec/support/queue_helpers")

# Epic #250, phase 1 — « À affecter » se restreint à un compte ou à une famille
# de comptes. L'arrêté du mois y renvoie filtré sur Stripe quand une recette
# attend sa correspondance de catégorie.
RSpec.describe "Comptabilité — À affecter, filtré", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include QueueHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity }
  let!(:bank) { build_cash_account(entity, build_general_account(code: "550000", name: "Banque")) }
  let!(:stripe) do
    CashAccount.create!(name: "Stripe Tranches de Vie", kind: "stripe", legal_entity: entity,
                        general_account: build_general_account(code: "551000", name: "Stripe"),
                        stripe_account_key: "tranche_de_vie", stripe_mode: "ledger")
  end
  let!(:ligne_banque) { build_cash_entry(bank, label: "Virement Triodos") }
  let!(:ligne_stripe) { build_cash_entry(stripe, label: "Vente pain Stripe", amount_cents: 1_000) }

  before { sign_in user }

  it "montre toute la file sans filtre" do
    get finance_unallocated_cash_entries_path

    expect(titres_de_file).to contain_exactly("Virement Triodos", "Vente pain Stripe")
  end

  it "restreint la file à une famille de comptes et le dit" do
    get finance_unallocated_cash_entries_path(kind: "stripe")

    expect(titres_de_file).to eq(["Vente pain Stripe"])
    expect(inertia.props[:filter]["chips"].sole["removeHref"]).to eq(finance_unallocated_cash_entries_path)
  end

  it "restreint la file à un compte précis" do
    get finance_unallocated_cash_entries_path(cash_account_id: bank.id)

    expect(titres_de_file).to eq(["Virement Triodos"])
  end

  it "ignore un filtre de famille inconnu" do
    get finance_unallocated_cash_entries_path(kind: "licorne")

    expect(titres_de_file).to contain_exactly("Virement Triodos", "Vente pain Stripe")
  end

  # Le journal Trésorerie : recherche et pagination (Michael, 2026-09-20).
  describe "le journal" do
    def titres_du_journal = inertia.props[:days].flat_map { |day| day["lines"].map { |line| line["title"] } }

    it "cherche dans la communication, la contrepartie et le libellé" do
      ligne_banque.update!(communication: "Épicerie", counterparty_name: "Vanhamme - de Tiege")

      get finance_cash_entries_path(q: "epicerie", from: "2026-01-01", to: "2026-12-31")

      expect(inertia.props[:days].sole["lines"].sole["party"]).to eq("Vanhamme - de Tiege")
      expect(inertia.props[:searched]).to eq("« epicerie »")
    end

    it "garde la période quand on efface une recherche qui ne rend rien" do
      get finance_cash_entries_path(q: "zzzintrouvable", from: "2026-01-01", to: "2026-12-31")

      expect(inertia.props[:days]).to be_empty
      expect(inertia.props[:urls]["clearSearch"]).to eq(finance_cash_entries_path(from: "2026-01-01", to: "2026-12-31"))
    end

    # Michael, 2026-10-19 : « je dois pouvoir faire une recherche par montant ».
    it "cherche par montant, en valeur absolue" do
      ligne_banque.update!(amount_cents: -4_590)

      get finance_cash_entries_path(amount: "45,90", from: "2026-01-01", to: "2026-12-31")

      expect(titres_du_journal).to eq(["Virement Triodos"])
      expect(inertia.props[:page]["total"]).to eq(1)
      expect(inertia.props[:searched]).to include("45,90")
    end

    it "le dit quand le montant ne se lit pas, sans rien filtrer" do
      get finance_cash_entries_path(amount: "beaucoup", from: "2026-01-01", to: "2026-12-31")

      expect(inertia.props[:unreadableAmount]).to be(true)
      expect(inertia.props[:page]["total"]).to eq(2)
    end

    it "pagine sans toucher au compteur « à affecter », qui reste global" do
      get finance_cash_entries_path(from: "2026-01-01", to: "2026-12-31")

      expect(inertia.props[:page]["total"]).to eq(2)
      expect(inertia.props[:pending]["count"]).to eq(2)
    end
  end

end
