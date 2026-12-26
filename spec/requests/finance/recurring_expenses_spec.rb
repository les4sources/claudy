require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Comptabilité > Fournisseurs > Charges fixes (2026-09-30).
RSpec.describe "Comptabilité > Charges fixes", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "compta-charges@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:orange) { ThirdParty.create!(name: "Orange Belgium", kind: "supplier") }

  before { sign_in user }

  it "dit son vide" do
    get finance_recurring_expenses_path

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("finance/recurring_expenses/index")
    expect(inertia.props[:expenses]).to eq([])
  end

  it "crée une charge avec un montant saisi à la belge, puis la liste" do
    post finance_recurring_expenses_path, params: { recurring_expense: {
      label: "Abonnement internet Voo", third_party_id: orange.id, legal_entity_id: entity.id,
      amount: "67,76", frequency: "monthly", first_due_on: "2026-10-27", active: "1"
    } }

    expect(response).to redirect_to(finance_recurring_expenses_path)
    voo = RecurringExpense.last
    expect(voo.amount_cents).to eq(6_776)
    expect(voo.third_party).to eq(orange)

    get finance_recurring_expenses_path
    expect(inertia.props[:expenses].sole).to include("label" => "Abonnement internet Voo", "yearlyCents" => 81_312) # 12 × 67,76
  end

  it "refuse une charge sans montant et le dit" do
    post finance_recurring_expenses_path, params: { recurring_expense: {
      label: "Voo", legal_entity_id: entity.id, amount: "", frequency: "monthly", first_due_on: "2026-10-27"
    } }

    follow_redirect!
    expect(inertia.props[:errors]).to have_key("amountCents")
    expect(RecurringExpense.count).to eq(0)
  end

  it "modifie puis supprime une charge" do
    voo = RecurringExpense.create!(legal_entity: entity, label: "Voo", amount_cents: 6_776,
                                   frequency: "monthly", first_due_on: Date.new(2026, 10, 27))

    patch finance_recurring_expense_path(voo), params: { recurring_expense: { amount: "69,90" } }
    expect(voo.reload.amount_cents).to eq(6_990)

    delete finance_recurring_expense_path(voo)
    expect(response).to redirect_to(finance_recurring_expenses_path)
    expect(RecurringExpense.count).to eq(0)
  end

  it "préremplit le formulaire depuis une facture d'achat (« Cette charge revient »)" do
    build_fiscal_year(entity)
    charges = build_general_account(code: "614000", name: "Télécom", klass: 6, nature: "expense")
    invoice = PurchaseInvoice.create!(legal_entity: entity, third_party: orange, number: "F-1",
                                      issued_on: Date.new(2026, 9, 1), due_on: Date.new(2026, 9, 27), total_cents: 6_776)
    invoice.purchase_invoice_lines.create!(general_account: charges, amount_cents: 6_776)

    get finance_purchase_invoice_path(invoice)
    link = Nokogiri::HTML(response.body).css("a").find { |a| a.text.include?("Cette charge revient") }
    expect(link).to be_present

    get link["href"]
    expect(inertia.props[:expense]).to include("label" => "Orange Belgium", "amountCents" => 6_776, "firstDueOn" => "2026-10-27",
                                               "thirdPartyId" => orange.id.to_s, "generalAccountId" => charges.id.to_s)
  end

  # Michael (2026-10-30) : choisir la structure en haut de page.
  it "filtre par structure, total compris, et préremplit la nouvelle charge" do
    srl = build_legal_entity(name: "Les 4 Sources SRL", form: "srl")
    RecurringExpense.create!(legal_entity: entity, label: "Assurance Fondation", amount_cents: 10_000,
                             frequency: "monthly", first_due_on: Date.new(2026, 10, 1))
    RecurringExpense.create!(legal_entity: srl, label: "Comptable SRL", amount_cents: 5_000,
                             frequency: "monthly", first_due_on: Date.new(2026, 10, 1))

    get finance_recurring_expenses_path
    expect(inertia.props[:expenses].map { |row| row["label"] }).to contain_exactly("Assurance Fondation", "Comptable SRL")
    expect(inertia.props).to include(yearlyCents: 180_000, entityName: nil)

    get finance_recurring_expenses_path(legal_entity_id: srl.id)
    expect(inertia.props[:expenses].sole["label"]).to eq("Comptable SRL")
    expect(inertia.props).to include(yearlyCents: 60_000, entityName: "Les 4 Sources SRL")
    expect(inertia.props[:entities].find { |pill| pill["current"] }["label"]).to eq("Les 4 Sources SRL")

    get inertia.props[:urls]["new"]
    expect(inertia.props[:expense]["legalEntityId"]).to eq(srl.id.to_s)
  end
end
