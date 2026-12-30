require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Comptabilité › Clôture › Montants reportés (demande de Gaëlle, 2026-12-30).
RSpec.describe "Comptabilité > Montants reportés", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "reports@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:y2025) { build_fiscal_year(entity, year: 2025) }
  let!(:banque) { build_general_account(code: "550000", name: "Triodos") }
  let!(:acquis) { build_general_account(code: "491000", name: "Produits acquis", klass: 4) }
  let!(:epicerie) { build_general_account(code: "700001", name: "Épicerie", klass: 7, nature: "revenue") }
  let!(:triodos) { build_cash_account(entity, banque, name: "Fondation — Triodos") }

  before do
    travel_to Time.zone.parse("2027-01-28 13:15")
    sign_in user
    post_simple_entry(entity: entity.reload, debit_account: acquis, credit_account: epicerie, amount_cents: 20_000, entry_date: Date.new(2025, 12, 31), label: "Épicerie décembre")
    Accounting::CloseFiscalYear.new(fiscal_year: y2025.reload).run!
    build_fiscal_year(entity, year: 2027)
  end

  def account = inertia.props[:accounts].sole

  it "ouvre l'exercice à clôturer et solde un montant avec la ligne de banque" do
    entry = build_cash_entry(triodos, amount_cents: 20_000, entry_date: Date.new(2026, 1, 14))

    get finance_carried_items_path

    expect_inertia.to render_component("finance/carried_items/index")
    expect(inertia.props[:year]).to eq("label" => "2026", "closed" => false)
    expect(account).to include("code" => "491000", "carriedCents" => 20_000, "openCents" => 20_000)
    candidate = account["openItems"].sole["candidates"].sole
    expect(candidate).to include("pending" => true, "cents" => 20_000, "refusal" => nil)
    expect(current_subnav_label(:accounting)).to eq("Montants reportés")

    post candidate["settleUrl"]

    expect(response).to redirect_to(finance_carried_items_path(legal_entity_id: entity.id, annee: "2026"))
    expect(flash[:notice]).to include("Montant soldé")
    expect(entry.reload).to be_posted
    follow_redirect!
    expect(account).to include("openCents" => 0, "openItems" => [])
    expect(account["settledItems"].sole["settlements"].sole).to include("cents" => 20_000)
  end

  it "dit pourquoi une ligne d'un mois arrêté ne bouge pas" do
    entry = build_cash_entry(triodos, amount_cents: 20_000, entry_date: Date.new(2026, 1, 14))
    allocate(entry, account: epicerie, amount_cents: 20_000, entity: entity)
    Accounting::PostCashEntry.new(cash_entry: entry).run!
    allow(MonthClosing).to receive(:closed?).and_return(true)

    get finance_carried_items_path(legal_entity_id: entity.id, annee: 2026)
    candidate = account["openItems"].sole["candidates"].sole
    expect(candidate["refusal"]).to include("arrêté")

    post candidate["settleUrl"]
    expect(flash[:alert]).to include("arrêté")
  end

  it "se lit sans geste une fois l'exercice clôturé" do
    get finance_carried_items_path(annee: 2025)

    expect(inertia.props[:year]).to eq("label" => "2025", "closed" => true)
    expect(inertia.props[:accounts]).to eq([])
  end

  it "prépare l'opération diverse du montant, à l'envers" do
    get finance_carried_items_path
    get account["openItems"].sole["manualUrl"]

    expect_inertia.to render_component("finance/manual_entries/new")
    defaults = inertia.props[:defaults]
    expect(defaults).to include("entryDate" => "2026-01-01", "label" => "Solde du montant reporté de 2025")
    expect(defaults["lines"].first).to include("accountId" => acquis.id.to_s, "debitCents" => nil, "creditCents" => 20_000)
  end

  it "reste fermé à qui n'a pas le rôle Administratif" do
    user.update!(access_roles: %w[sourcier])

    get finance_carried_items_path

    expect(response).to redirect_to(root_path)
  end
end
