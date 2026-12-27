require "rails_helper"
require "support/airbnb_helpers"

# La ligne « Airbnb » de l'agenda (Michael, 2026-12-27) : ce qu'Airbnb annonce,
# sans ce qui est déjà encodé.
RSpec.describe "Agenda, ligne Airbnb", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "agenda-airbnb@les4sources.be", password: "password123") }
  let(:rooms) { %w[Romarin Balsamine].map { |name| Room.create!(name: name, code: name.first(3), level: 1) } }
  let(:hulotte) { Lodging.create!(name: "La Hulotte", airbnb_ical_url: AirbnbHelpers::AIRBNB_ICAL_URL) }
  let(:from) { Date.new(2026, 10, 21) }

  before do
    travel_to Time.zone.local(2026, 10, 14, 10)
    rooms.each { |room| LodgingRoom.create!(lodging: hulotte, room: room) }
    hulotte.airbnb_reservations.create!(external_id: "HMAAA", code: "HMAAA", from_date: from, to_date: from + 2,
                                        url: "https://www.airbnb.com/hosting/reservations/details/HMAAA")
    # Lu à l'instant : l'agenda ne relit pas Airbnb.
    hulotte.update_columns(airbnb_checked_at: Time.current)
    sign_in user
  end

  def booking(from_date: from, to_date: from + 2, **attrs)
    Booking.create!(firstname: "Alix", from_date: from_date, to_date: to_date, adults: 2, status: "confirmed", **attrs)
  end

  def line
    get "/", params: { date: "2026-10-01" }
    inertia.props[:airbnb]
  end

  def entry = line["reservations"].sole

  it "dit « À encoder » et mène à la réservation sur Airbnb" do
    expect(entry).to include("title" => "La Hulotte", "start" => "2026-10-21", "end" => "2026-10-23", "status" => "missing",
                             "code" => "HMAAA", "stayUrl" => nil, "url" => /airbnb/)
  end

  it "ne montre plus une réservation encodée aux mêmes dates" do
    booking(lodging: hulotte, platform: "airbnb")
    expect(line["reservations"]).to be_empty
  end

  it "ouvre le séjour encodé à d'autres dates" do
    stay = Stay.create!(customer: Customers::UpsertByEmail.call(email: "alix@example.com", attrs: { first_name: "Alix" }),
                        source: "ota", status: "confirmed", arrival_date: from, departure_date: from + 3)
    StayItem.create!(stay: stay, bookable: booking(lodging: hulotte, platform: "airbnb", to_date: from + 3))

    expect(entry).to include("status" => "dates", "stayUrl" => "/stays/#{stay.id}")
  end

  it "reconnaît l'hébergement par ses chambres, toutes ses chambres" do
    alone = booking
    Reservation.create!(booking: alone, room: rooms.first, date: from)
    expect(entry["status"]).to eq("missing")

    Reservation.create!(booking: alone, room: rooms.last, date: from)
    expect(line["reservations"]).to be_empty
  end

  it "signale des dates différentes, et ignore une réservation annulée" do
    moved = booking(lodging: hulotte, platform: "airbnb", to_date: from + 3)
    expect(entry["status"]).to eq("dates")

    moved.update!(status: "canceled")
    expect(entry["status"]).to eq("missing")
  end

  it "prévient quand Airbnb ne répond plus" do
    expect(line["problem"]).to be_nil
    hulotte.update_columns(airbnb_sync_error: "Airbnb a répondu 500.")
    expect(line).to include("problem" => /La Hulotte/, "settingsUrl" => "/lodgings")
  end

  it "se lit sans lien pour un rôle qui n'ouvre pas les séjours" do
    user.update!(access_roles: ["kid"])
    expect(entry).to include("status" => "missing", "stayUrl" => nil, "url" => nil)
  end

  it "relit Airbnb quand la dernière lecture date" do
    hulotte.update_columns(airbnb_checked_at: 1.hour.ago)
    feed = stub_airbnb(airbnb_reserved("HMBBB", from + 5, from + 6))

    line
    expect(feed).to have_been_requested.once
  end
end
