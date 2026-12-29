require "rails_helper"

# Un séjour offert (prix imposé de 0 €) n'apporte rien au chiffre d'affaires,
# même si ses réservations gardent leur tarif (Michael, 2026-12-29 : 102 créneaux
# de cuisine de Tranches de Vie comptés 110 € chacun en 2027).
RSpec.describe "Reporting — séjours offerts", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "offerts@les4sources.be", password: "password123") }
  let!(:lodging) { Lodging.create!(name: "La Hulotte test", show_on_reports: true) }
  let(:customer) { Customer.create!(first_name: "Ana", last_name: "Test", email: "ana@example.com") }

  before { sign_in user }

  def attributes(month)
    { status: "confirmed", from_date: Date.new(2027, month, 5), to_date: Date.new(2027, month, 7),
      firstname: "Ana", lastname: "Test", email: "ana@example.com" }
  end

  def stay_with(bookable, override:)
    stay = Stay.create!(customer: customer, status: "confirmed", source: "manual", price_override_cents: override,
                        arrival_date: bookable.from_date, departure_date: bookable.to_date)
    StayItem.create!(stay: stay, bookable: bookable)
    stay
  end

  def lodging_booking(month, override:, price_cents: 40_000)
    Booking.create!(**attributes(month), lodging: lodging, price_cents: price_cents, adults: 2, children: 0)
           .tap { |booking| stay_with(booking, override: override) }
  end

  def space_booking(month, override:, price_cents: 11_000)
    SpaceBooking.create!(**attributes(month), price_cents: price_cents).tap { |booking| stay_with(booking, override: override) }
  end

  it "ne compte ni l'espace ni l'hébergement d'un séjour à 0 €, dans le tableau comme dans les graphes" do
    space_booking(1, override: 0)
    space_booking(1, override: nil, price_cents: 19_000)
    lodging_booking(1, override: 0)
    lodging_booking(1, override: nil, price_cents: 45_000)

    get reports_path(year: 2027)

    january = inertia.props[:months].first
    expect(january).to include("spaceCents" => 19_000, "lodgingCents" => 45_000)
    # L'occupation compte toujours le lieu prêté : 2 séjours × 2 personnes × 2 nuits.
    expect(january["beds"]).to eq(8)
    expect(inertia.props[:lodgings].sole["months"].first["revenueCents"]).to eq(45_000)
    expect(inertia.props[:origins].sum { |row| row["amountCents"] }).to eq(45_000)
    slices = inertia.props[:activitySlices].to_h { |slice| [slice["label"], slice["amountCents"]] }
    expect(slices).to include("Hébergements" => 45_000, "Salles" => 19_000)
  end

  it "garde un séjour au prix imposé non nul, et une réservation sans séjour" do
    space_booking(2, override: 5_000)
    SpaceBooking.create!(**attributes(2), price_cents: 7_000)

    get reports_path(year: 2027)

    expect(inertia.props[:months][1]["spaceCents"]).to eq(18_000)
  end

  it "suit la même règle sur la page d'un hébergement" do
    lodging_booking(3, override: 0)
    lodging_booking(3, override: nil, price_cents: 60_000)

    get lodging_reports_path(lodging, year: 2027)

    expect(inertia.props[:totals]).to include("bookings" => 2, "revenueCents" => 60_000, "bookingCents" => 30_000)
  end
end
