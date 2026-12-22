require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Comptabilité › Clôture › TVA (Michael, 2026-12-22).
RSpec.describe "Comptabilité > TVA", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "tva@les4sources.be", password: "password123") }

  before do
    travel_to Time.zone.parse("2027-01-10 10:00")
    sign_in user
  end

  it "dit quand aucune structure n'est assujettie" do
    build_legal_entity(name: "Fondation Les 4 Sources")

    get finance_vat_returns_path
    expect(inertia.props[:accounts]).to be_nil
    get finance_vat_listing_path
    expect(inertia.props[:entities]).to be_empty
    get finance_vat_return_path("2026-T4")
    expect(response).to redirect_to(finance_vat_returns_path)
  end

  context "avec une structure assujettie" do
    let!(:entity) { LegalEntity.create!(name: "Domaine SRL", form: "srl", vat_regime: "subject") }
    let!(:year) { build_fiscal_year(entity, year: 2026) }
    let!(:clients) { build_general_account(code: "400000", name: "Clients", klass: 4) }
    let!(:payer) { build_general_account(code: "451000", name: "TVA à payer", klass: 4, nature: "liability") }
    let!(:ventes) { build_general_account(code: "705000", name: "Locations", klass: 7, nature: "revenue") }
    let!(:banque) { build_general_account(code: "550000", name: "Banque") }
    let!(:client) { ThirdParty.create!(code: "CLI", name: "Client belge", kind: "customer", vat_number: "BE0403170701") }

    def sale(net, vat)
      lines = [{ account: clients, third_party: client, debit_cents: net + vat }, { account: ventes, credit_cents: net }]
      lines << { account: payer, credit_cents: vat } unless vat.zero?
      Accounting::PostDocument.new(legal_entity: entity, journal: "sales", entry_date: Date.new(2026, 11, 3), label: "Vente #{net}", lines: lines).run!
    end

    let!(:taxee) { sale(100_000, 21_000) }
    let!(:sans_tva) { sale(40_000, 0) }

    it "montre l'année et la compare au grand livre" do
      post_simple_entry(entity: entity, debit_account: payer, credit_account: banque, amount_cents: 1_000, journal: "bank", entry_date: Date.new(2026, 12, 1))

      get finance_vat_returns_path(year: 2026)
      expect_inertia.to render_component("finance/vat_returns/index")
      expect(inertia.props[:quarters].last).to include("key" => "2026-T4", "dueLabel" => "25 janvier 2027", "balanceCents" => 21_000, "pendingCount" => 1)
      expect(inertia.props[:accounts]).to include("owedCents" => 20_000, "paidCents" => 1_000, "yearCents" => 21_000)
      expect(inertia.props[:guide]["terms"].map { |t| t["word"] }).to include("TVA")
    end

    it "précise une pièce, note le dépôt, puis rouvre" do
      path = finance_vat_return_path("2026-T4")
      params = { legal_entity_id: entity.id }

      post path, params: params
      expect(flash[:alert]).to include("Précise d'abord")

      patch treat_finance_vat_return_path("2026-T4"), params: params.merge(journal_entry_id: sans_tva.id, treatment: "standard")
      expect(flash[:alert]).to include("n'existe pas")
      patch treat_finance_vat_return_path("2026-T4"), params: params.merge(journal_entry_id: sans_tva.id, treatment: "exempt")
      expect(VatTreatment.sole).to have_attributes(treatment: "exempt", user: user)

      post path, params: params.merge(vat_return: { declared_cents: 21_000, filed_on: "2027-01-09" })
      expect(VatReturn.sole).to have_attributes(declared_cents: 21_000, filed_on: Date.new(2027, 1, 9), user: user)

      get path, params: params
      expect(inertia.props[:filing]).to include("filed" => true, "reopenable" => true)
      expect(inertia.props[:operations].flat_map { |o| o["choices"] }).to be_empty
      patch treat_finance_vat_return_path("2026-T4"), params: params.merge(journal_entry_id: sans_tva.id, treatment: "")
      expect(flash[:alert]).to include("rouvre-le")

      delete path, params: params
      expect(VatReturn.count).to eq(0)
      patch treat_finance_vat_return_path("2026-T4"), params: params.merge(journal_entry_id: sans_tva.id, treatment: "")
      expect(VatTreatment.count).to eq(0)
    end

    it "écarte un client exempté du listing, puis le reprend" do
      get finance_vat_listing_path(year: 2026)
      expect_inertia.to render_component("finance/vat_listings/show")
      expect(inertia.props[:listed]).to include("count" => 1, "baseCents" => 100_000)
      expect(inertia.props[:pendingCount]).to eq(1)

      patch finance_vat_listing_path, params: { year: 2026, third_party_id: client.id, vat_exempt: "true" }
      expect(client.reload).to be_vat_exempt
      get finance_vat_listing_path(year: 2026)
      expect(inertia.props[:listed]["count"]).to eq(0)

      patch finance_vat_listing_path, params: { year: 2026, third_party_id: client.id, vat_exempt: "false" }
      expect(client.reload).not_to be_vat_exempt
    end
  end
end
