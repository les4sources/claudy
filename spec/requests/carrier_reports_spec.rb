require "rails_helper"

# Reporting › Porteurs (Michael, 2026-12-17) : sur une année, ce qui est dû aux
# porteurs et ce qui leur a déjà été relevé et payé.
RSpec.describe "Reporting — porteurs d'activité", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "reporting-porteurs@les4sources.be", password: "password123") }
  let!(:carrier) { Human.create!(name: "Olivier Test", email: "olivier-test@les4sources.be") }
  let!(:other) { Human.create!(name: "Béné Test", email: "bene-test@les4sources.be") }
  let!(:grimpe) { Experience.create!(name: "Grimpe test", human: carrier, duration_hours: 2) }
  let!(:anes) { Experience.create!(name: "Ânes test", human: other, duration_hours: 2) }
  let(:customer) { Customer.create!(email: "porteurs-reporting@example.com", customer_type: "individual") }
  let(:stay) { Stay.create!(customer: customer, source: "manual", status: "confirmed") }

  before { sign_in user }

  def booking(on:, exp: grimpe, fee: 8_000, outcome: "held", performed_by: nil)
    slot = ExperienceAvailability.create!(experience: exp, available_on: on, starts_at: "10:00")
    record = ExperienceBooking.create!(experience_availability: slot, stay: stay, participants: 2, status: "confirmed")
    record.update_columns(outcome: outcome, carrier_fee_cents: fee, performed_by_id: performed_by&.id)
    record.reload
  end

  def statement(human, status, *bookings)
    record = CarrierStatement.create!(human: human, status: status, period_from: Date.new(2026, 1, 1),
                                      period_to: Date.new(2026, 12, 31))
    bookings.each do |b|
      record.carrier_statement_lines.create!(experience_booking: b, fee_cents: b.carrier_fee_cents,
                                             occurred_on: b.experience_availability.available_on)
    end
    record.update_columns(total_fee_cents: record.carrier_statement_lines.sum(:fee_cents))
    record
  end

  describe Reports::CarrierYear do
    it "range chaque prestation de l'année dans un seul état" do
      paid = booking(on: Date.new(2026, 3, 10), exp: anes)
      statement(other, "paid", paid)
      issued = booking(on: Date.new(2026, 5, 4))
      draft = booking(on: Date.new(2026, 6, 4))
      statement(carrier, "issued", issued)
      statement(carrier, "draft", draft)
      booking(on: Date.new(2026, 7, 1)) # tenue, jamais relevée
      booking(on: Date.new(2026, 7, 2), fee: 0) # retirée d'un relevé : plus due
      booking(on: Date.new(2026, 8, 1), outcome: nil) # à confirmer
      booking(on: Date.new(2025, 7, 1)) # autre année
      booking(on: Date.new(2026, 9, 1), exp: anes, performed_by: carrier) # tenue par un autre que le porteur de l'activité

      report = described_class.new(year: 2026, today: Date.new(2026, 12, 17))
      totals = report.totals

      expect(totals.cents("paid")).to eq(8_000)
      expect(totals.cents("issued")).to eq(8_000)
      expect(totals.cents("draft")).to eq(8_000)
      expect(totals.cents("pending")).to eq(16_000)
      expect(totals.cents("to_confirm")).to eq(8_000)
      expect(totals.owed_cents).to eq(32_000)
      expect(totals.total_cents).to eq(40_000)

      olivier = report.rows.find { |row| row.human == carrier }
      expect(olivier.sums.owed_cents).to eq(32_000)
      expect(olivier.statements.map(&:status)).to contain_exactly("issued", "draft")
      expect(report.rows.first.human).to eq(carrier) # le plus dû d'abord
      expect(report.by_month[7].cents("pending")).to eq(8_000)
      expect(report.by_month[1].any?).to be(false)
    end

    it "partage un relevé à cheval sur deux années selon la date des prestations" do
      december = booking(on: Date.new(2025, 12, 20))
      january = booking(on: Date.new(2026, 1, 10))
      statement(carrier, "paid", december, january)

      expect(described_class.new(year: 2025).totals.cents("paid")).to eq(8_000)
      expect(described_class.new(year: 2026).totals.cents("paid")).to eq(8_000)
    end

    it "garde un porteur passé inactif" do
      booking(on: Date.new(2026, 4, 1))
      carrier.update_columns(status: "inactive")

      expect(described_class.new(year: 2026).rows.map { |row| row.human&.name }).to include("Olivier Test")
    end
  end

  it "rend l'écran React de l'année avec ses chiffres" do
    statement(carrier, "issued", booking(on: Date.new(2026, 5, 4)))

    get carrier_reports_path(year: 2026)

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("carrier_reports/show")
    props = inertia.props
    expect(props[:year]).to eq(2026)
    expect(props[:totals]["issuedCents"]).to eq(8_000)
    olivier = props[:carriers].find { |c| c["name"] == "Olivier Test" }
    expect(olivier["statements"].first["url"]).to eq(finance_carrier_statement_path(CarrierStatement.last))
    expect(props[:statementsUrl]).to eq(finance_carrier_statements_path)
  end

  it "ne donne pas les liens de la compta à qui ne la lit pas" do
    user.update!(access_roles: ["sourcier"])
    statement(carrier, "issued", booking(on: Date.new(2026, 5, 4)))

    get carrier_reports_path(year: 2026)

    expect(inertia.props[:carriers].first["statements"].first["url"]).to be_nil
    expect(inertia.props[:statementsUrl]).to be_nil
  end

  it "reste réservé aux Sourciers, comme le reste du Reporting" do
    user.update!(access_roles: ["administratif"])

    get carrier_reports_path(year: 2026)

    expect(response).not_to have_http_status(:ok)
  end

  it "est accessible depuis la sous-navigation du reporting" do
    get reports_path(year: 2026)

    expect(response.body).to include(carrier_reports_path)
  end
end
