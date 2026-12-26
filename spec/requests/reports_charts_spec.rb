require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Issue #276 — les deux graphes de `/reports`. On vérifie qu'ils s'affichent,
# qu'ils suivent l'année de la navigation, et surtout que le graphe des
# hébergements retombe sur le total du tableau juste au-dessus.
RSpec.describe "Reporting — graphes de l'année", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "graphes@les4sources.be", password: "password123") }
  let!(:lodging) { Lodging.create!(name: "La Chevêche test", show_on_reports: true) }

  before { sign_in user }

  def booking(year:, month:, price_cents:)
    Booking.create!(lodging: lodging, status: "confirmed", price_cents: price_cents,
                    from_date: Date.new(year, month, 10), to_date: Date.new(year, month, 12),
                    firstname: "Ana", lastname: "Test", email: "ana@example.com",
                    adults: 2, children: 0)
  end

  it "donne aux graphes une série par hébergement et les parts de l'accueil" do
    booking(year: 2026, month: 4, price_cents: 120_000)

    get reports_path(year: 2026)

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("reports/index")
    serie = inertia.props[:lodgingSeries].sole
    expect(serie).to include("label" => "La Chevêche test")
    expect(serie["monthlyCents"][3]).to eq(120_000)
    expect(inertia.props[:activitySlices].first).to include("label" => "Hébergements", "amountCents" => 120_000)
  end

  it "suit l'année de la navigation" do
    booking(year: 2025, month: 2, price_cents: 50_000)

    get reports_path(year: 2025)
    expect(inertia.props[:months][1]).to include("lodgingCents" => 50_000)

    get reports_path(year: 2024)
    expect(inertia.props[:months].sum { |month| month["lodgingCents"] }).to eq(0)
  end

  it "dit que le bar n'est pas encore encodé plutôt que d'afficher zéro" do
    booking(year: 2026, month: 4, price_cents: 120_000)
    build_general_account(code: "701001", name: "Bar", klass: 7, nature: "revenue")
    build_general_account(code: "701002", name: "Cellier", klass: 7, nature: "revenue")

    get reports_path(year: 2026)

    bar = inertia.props[:activitySlices].find { |slice| slice["label"] == "Bar" }
    expect(bar).to include("amountCents" => 0, "note" => "pas encore encodé en comptabilité")
  end

  it "fait retomber le graphe et les revenus par lieu sur le total « Hébergements » du tableau" do
    booking(year: 2026, month: 4, price_cents: 120_000)
    booking(year: 2026, month: 9, price_cents: 80_000)

    get reports_path(year: 2026)

    expect(inertia.props[:months].sum { |month| month["lodgingCents"] }).to eq(200_000)
    expect(inertia.props[:lodgingSeries].sum { |serie| serie["monthlyCents"].sum }).to eq(200_000)
    expect(inertia.props[:lodgings].sole["months"].sum { |month| month["revenueCents"] }).to eq(200_000)
  end

  it "compte les lits à la nuit et réunit l'origine web" do
    booking(year: 2026, month: 4, price_cents: 120_000).update!(platform: "airbnb")
    booking(year: 2026, month: 5, price_cents: 10_000).update!(platform: "web")

    get reports_path(year: 2026)

    expect(inertia.props[:months][3]).to include("beds" => 4)
    expect(inertia.props[:origins].map { |origin| origin.values_at("label", "amountCents") }).to eq([["Airbnb", 120_000], ["Web", 10_000]])
  end

  it "donne l'occupation d'un hébergement, au même chiffre dans la vue d'ensemble et sur sa page" do
    stay = booking(year: 2026, month: 4, price_cents: 120_000)
    room = Room.create!(name: "Chambre test", level: 1)
    [10, 11].each { |day| Reservation.create!(booking: stay, room: room, date: Date.new(2026, 4, day)) }

    get reports_path(year: 2026)
    overview = inertia.props[:lodgings].sole["months"][3]
    expect(overview["days"].count { |day| day["busy"] }).to eq(2)
    expect(overview["rate"]).to eq(6)

    get lodging_reports_path(lodging, year: 2026)
    expect_inertia.to render_component("reports/lodging")
    april = inertia.props[:months][3]
    expect(april["days"]).to eq(overview["days"])
    expect(april["figures"]).to include("bookings" => 1, "people" => 2, "rate" => 6, "revenueCents" => 120_000, "nightCents" => 60_000, "beds" => 4)
    expect(inertia.props[:totals]).to include("revenueCents" => 120_000)
  end
end
