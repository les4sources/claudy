require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Ce que la TVA de la SRL prend sur la part des 4 Sources (Michael, 2026-12-30).
RSpec.describe "Situation financière — le coût de la TVA", type: :request do
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let!(:srl) { build_legal_entity(name: "La SRL", form: "srl").tap { |entity| entity.update!(vat_regime: "subject") } }
  let!(:company) { ThirdParty.create!(name: "La SRL", kind: "supplier") }
  let!(:via_srl) { Human.create!(name: "Camille", carrier_payee: company) }
  let!(:volunteer) { Human.create!(name: "Dominique") }
  let(:customer) { Customer.create!(email: "groupe@example.com", first_name: "Léa", customer_type: "individual") }
  let(:stay) { Stay.create!(customer: customer, status: "confirmed", arrival_date: Date.new(2026, 6, 1), departure_date: Date.new(2026, 6, 3)) }

  around { |example| travel_to(Time.zone.local(2026, 10, 30, 10)) { example.run } }
  before { sign_in User.create!(email: "admin-tva@les4sources.be", password: "password123") }

  def props(year: nil)
    get finance_situation_vat_cost_path(year: year)
    expect(response).to have_http_status(:ok)
    inertia.props.deep_stringify_keys
  end

  def kind(key, **) = props(**)["kinds"].find { |row| row["key"] == key }

  def meal(human: via_srl, **attrs)
    MealOrder.create!({ kind: "repas", moment: "midi", people: 10, date: Date.new(2026, 6, 2), contact_label: "Un groupe", responsible_human: human,
                        status: "confirmed", validation: "accepted", skip_notifications: true }.merge(attrs))
  end

  def activity(human, on: Date.new(2026, 6, 2), stay: self.stay)
    experience = Experience.create!(name: "Atelier de #{human.name}", human: human, duration: 60, fixed_price_cents: 6_000)
    slot = ExperienceAvailability.create!(experience: experience, available_on: on, starts_at: "10:00")
    ExperienceBooking.create!(stay: stay, experience_availability: slot, participants: 2, status: "confirmed", outcome: "held", performed_by: human, carrier_fee_cents: 4_000)
  end

  def settled_event(human)
    event = Event.create!(name: "Initiation", event_category: EventCategory.create!(name: "Formation"),
                          starts_at_date: Date.new(2026, 5, 2), ends_at_date: Date.new(2026, 5, 2), starts_at: Date.new(2026, 5, 2), ends_at: Date.new(2026, 5, 2),
                          attendees: 2, sales_amount_cents: 12_000, organizer_share_percent: 70)
    EventOrganizer.create!(event: event, human: human, weight: 1)
    EventCost.create!(event: event, label: "Matériel", amount_cents: 2_000, kind: "other")
    event
  end

  def settle!(event)
    fondation = build_legal_entity(name: "Fondation Les 4 Sources")
    build_fiscal_year(fondation)
    build_general_account(code: "616000", klass: 6, nature: "expense")
    build_general_account(code: "440000", klass: 4, nature: "liability")
    post event_settlement_path(event)
    expect(event.reload.event_settlement).to be_present
  end

  it "prend la TVA d'un repas sur la part des 4 Sources" do
    order = meal

    revenue = order.price_cents
    fee = ((revenue - 5_000) * 0.7).round
    vat = (fee * 0.21).round
    expect(kind("meals")).to include("count" => 1, "revenueCents" => revenue, "costsCents" => 5_000, "feeCents" => fee, "vatCents" => vat,
                                     "beforeCents" => revenue - 5_000 - fee, "afterCents" => revenue - 5_000 - fee - vat)
  end

  it "laisse 11,60 € d'une heure payée via la SRL, 20 € en volontariat" do
    activity(via_srl)
    activity(volunteer, on: Date.new(2026, 6, 3))

    row = kind("activities")
    expect(row["items"].pluck("person", "vatCents", "afterCents", "throughCompany")).to eq([["Camille", 840, 1_160, true], ["Dominique", 0, 2_000, false]])
    expect(row["note"]).to eq("40 € versés directement aux personnes, sans la SRL : pas de TVA. La SRL garde environ 10 € : elle verse 30 € par heure sur les 40 € qu’elle facture.")
  end

  it "ne compte ni un séjour annulé ni une autre année, et compte pour rien un séjour offert" do
    canceled = Stay.create!(customer: customer, status: "canceled", arrival_date: Date.new(2026, 6, 1), departure_date: Date.new(2026, 6, 3))
    activity(via_srl, stay: canceled)
    expect(kind("activities")["count"]).to eq(0)

    activity(volunteer, on: Date.new(2026, 6, 3))
    stay.update_column(:price_override_cents, 0)
    expect(kind("activities")).to include("count" => 1, "revenueCents" => 0, "afterCents" => -4_000)
    expect(kind("activities", year: 2025)["count"]).to eq(0)
  end

  it "ne compte un événement qu'une fois réglé : 70 + 14,70 de TVA, il reste 15,30" do
    event = settled_event(via_srl)
    expect(kind("events")).to include("count" => 0, "note" => "1 événement passé n’est pas encore réglé : il ne compte pas.")

    settle!(event)

    expect(kind("events")).to include("count" => 1, "note" => nil, "revenueCents" => 12_000, "costsCents" => 2_000, "feeCents" => 7_000,
                                      "vatCents" => 1_470, "beforeCents" => 3_000, "afterCents" => 1_530)
  end

  it "compte la TVA d'un partage de revenus émis, pas d'un brouillon" do
    lodging = Lodging.create!(name: "La tiny", price_night_cents: 10_000)
    agreement = RevenueShareAgreement.create!(lodging: lodging, beneficiary_name: "Alex", beneficiary_third_party: ThirdParty.create!(name: "Alex", kind: "supplier"),
                                              share_percent: 50, period: "quarterly", starts_on: Date.new(2026, 1, 1))
    statement = RevenueShareStatement.create!(revenue_share_agreement: agreement, period_from: Date.new(2026, 4, 1), period_to: Date.new(2026, 6, 30),
                                              base_cents: 20_000, share_cents: 10_000, status: "draft")
    expect(kind("shares")["count"]).to eq(0)

    statement.update_column(:status, "issued")
    expect(kind("shares")).to include("count" => 1, "vatCents" => 2_100, "afterCents" => 7_900)
  end

  it "dit la règle sur un montant rond" do
    rules = props["rules"].index_by { |rule| rule["key"] }

    expect(rules["events"]).to include("vatCents" => 1_470, "afterCents" => 1_530)
    expect(rules["meals"]).to include("vatCents" => 1_470, "afterCents" => 1_530)
    expect(rules["company"]).to include("vatCents" => 840, "afterCents" => 1_160, "note" => "La SRL reçoit 40 €, la personne en touche 30 € : 10 € restent à la SRL.")
    expect(rules["direct"]).to include("vatCents" => 0, "afterCents" => 2_000)
  end

  describe "les factures de la SRL" do
    let!(:client) { build_general_account(code: "400000", name: "Clients", klass: 4, nature: "asset") }
    let!(:sales) { build_general_account(code: "700000", name: "Ventes", klass: 7, nature: "revenue") }
    let!(:vat) { build_general_account(code: "451000", name: "TVA à payer", klass: 4, nature: "liability") }
    let!(:foundation_client) { ThirdParty.create!(name: "Les 4 Sources", kind: "customer") }

    def sale(label, net)
      tax = net * 21 / 100
      build_fiscal_year(srl) unless FiscalYear.exists?(legal_entity: srl)
      Accounting::PostDocument.new(legal_entity: srl, journal: "sales", entry_date: Date.new(2026, 7, 1), label: label, source: nil, lines: [
                                     { account: client, debit_cents: net + tax, third_party: foundation_client },
                                     { account: sales, credit_cents: net }, { account: vat, credit_cents: tax }
                                   ]).run!
    end

    it "sépare le pain, ce qui est déjà compté par prestation, et le reste" do
      sale("2026-001 · Fonctions support", 100_000)
      sale("2026-002 · Production de pains", 20_000)
      sale("2026-003 · Activités", 10_000)
      fondation = build_legal_entity(name: "Fondation Les 4 Sources")
      account = build_general_account(code: "616000", klass: 6, nature: "expense")
      invoice = PurchaseInvoice.create!(third_party: company, legal_entity: fondation, number: "2026-003", issued_on: Date.new(2026, 7, 1),
                                        total_cents: 12_100, status: "to_pay") { |i| i.purchase_invoice_lines.build(general_account: account, amount_cents: 12_100) }
      CarrierStatement.create!(human: via_srl, third_party: company, period_from: Date.new(2026, 6, 1), period_to: Date.new(2026, 6, 30),
                               total_fee_cents: 4_000, status: "invoiced", purchase_invoice: invoice)

      page = props
      groups = page["invoices"]["groups"]
      expect(groups.transform_values { |group| group["openVatCents"] }).to eq("bakery" => 4_200, "activities" => 1_260, "others" => 21_000)
      expect(groups["activities"]["linkedVatCents"]).to eq(840)
      expect(page["invoices"]["totalVatCents"]).to eq(27_300)
      expect(page["sources"]).to include("vatCents" => 5_460, "invoicedCents" => 5_460, "upcomingCents" => 0)
      # Tout, le fonctionnement seul, tout sauf le pain et le fonctionnement.
      expect(page["leads"].to_h { |lead| lead.values_at("key", "gainCents") }).to eq("unit" => 26_460, "running" => 21_000, "exempt" => 1_260)
    end

    it "ne propose aucune piste sans TVA" do
      expect(props["leads"]).to eq([])
    end
  end

  describe "ce qui est déjà facturé" do
    it "reste à venir tant qu'aucune facture de la SRL ne le comprend" do
      booking = activity(via_srl)
      expect(props["sources"]).to include("vatCents" => 840, "invoicedCents" => 0, "upcomingCents" => 840)

      fondation = build_legal_entity(name: "Fondation Les 4 Sources")
      account = build_general_account(code: "616000", klass: 6, nature: "expense")
      invoice = PurchaseInvoice.create!(third_party: company, legal_entity: fondation, number: "2026-009", issued_on: Date.new(2026, 7, 1),
                                        total_cents: 4_840, status: "to_pay") { |i| i.purchase_invoice_lines.build(general_account: account, amount_cents: 4_840) }
      statement = CarrierStatement.create!(human: via_srl, third_party: company, period_from: Date.new(2026, 6, 1), period_to: Date.new(2026, 6, 30),
                                           total_fee_cents: 4_000, status: "invoiced", purchase_invoice: invoice)
      statement.carrier_statement_lines.create!(experience_booking: booking, fee_cents: 4_000, occurred_on: Date.new(2026, 6, 2), label: "Atelier")

      expect(props["sources"]).to include("vatCents" => 840, "invoicedCents" => 840, "upcomingCents" => 0)
    end
  end

  it "reste fermée à un compte administratif" do
    sign_in User.create!(email: "admin@les4sources.be", password: "password123", access_roles: ["administratif"])
    get finance_situation_vat_cost_path
    expect(response).not_to have_http_status(:ok)
  end
end
