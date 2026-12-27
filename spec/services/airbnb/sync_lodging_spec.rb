require "rails_helper"
require "support/airbnb_helpers"

# Les réservations Airbnb d'un hébergement, relues dans son calendrier .ics
# (Michael, 2026-12-27).
RSpec.describe Airbnb::SyncLodging do
  include ActiveSupport::Testing::TimeHelpers

  let(:url) { AirbnbHelpers::AIRBNB_ICAL_URL }
  let(:lodging) { Lodging.create!(name: "La Hulotte", airbnb_ical_url: url) }
  let(:today) { Date.new(2026, 10, 14) }

  before { travel_to Time.zone.local(2026, 10, 14, 10) }

  def sync = described_class.new(lodging).run
  def codes = lodging.airbnb_reservations.order(:from_date).pluck(:code)

  it "garde les réservations, pas les nuits bloquées" do
    stub_airbnb(airbnb_reserved("HMAAA", today + 3, today + 5), airbnb_blocked(today + 8, today + 9))

    expect(sync).to be(true)

    expect(lodging.airbnb_reservations.sole).to have_attributes(
      code: "HMAAA", from_date: today + 3, to_date: today + 5,
      url: "https://www.airbnb.com/hosting/reservations/details/HMAAA"
    )
    expect(lodging.reload).to have_attributes(airbnb_synced_at: Time.current, airbnb_sync_error: nil)
  end

  it "suit un changement de dates, oublie une annulation et garde les séjours commencés" do
    stub_airbnb(airbnb_reserved("HMPASSE", today - 1, today + 1), airbnb_reserved("HMBOUGE", today + 3, today + 5),
                airbnb_reserved("HMANNULE", today + 10, today + 12))
    sync
    stub_airbnb(airbnb_reserved("HMBOUGE", today + 4, today + 6))
    sync

    expect(codes).to eq(%w[HMPASSE HMBOUGE])
    expect(lodging.airbnb_reservations.find_by(code: "HMBOUGE").from_date).to eq(today + 4)
  end

  it "ne touche à rien quand Airbnb répond mal, et le dit" do
    stub_airbnb(airbnb_reserved("HMAAA", today + 3, today + 5))
    sync

    { { status: 404 } => /404/, { status: 200, body: "<html></html>" } => /lisible/,
      { status: 200, body: airbnb_calendar.sub("END:VCALENDAR", "") } => /lisible/ }.each do |response, message|
      stub_request(:get, url).to_return(**response)
      expect(sync).to be(false)
      expect(lodging.reload.airbnb_sync_error).to match(message)
    end
    stub_request(:get, url).to_timeout
    expect(sync).to be(false)
    expect(codes).to eq(["HMAAA"])
  end

  it "ne suit une redirection que chez Airbnb" do
    stub_request(:get, url).to_return(status: 302, headers: { "Location" => "https://intranet.example.com/calendar/ical/1.ics" })

    expect(sync).to be(false)
    expect(lodging.reload.airbnb_sync_error).to be_present
  end

  it "n'accepte que l'adresse d'un calendrier Airbnb" do
    %w[https://www.airbnb.be/calendar/ical/1.ics?s=a https://fr.airbnb.be/calendar/ical/1.ics https://www.airbnb.co.uk/calendar/ical/1.ics
       https://www.airbnb.com/calendar/ical/t/0123456789abcdef0123456789abcdef.ics].each do |good|
      expect(Airbnb::Feed.valid_url?(good)).to be(true), good
    end
    %w[http://www.airbnb.com/calendar/ical/1.ics https://airbnb.evil.com/calendar/ical/1.ics https://www.airbnb.com/rooms/1
       https://www.airbnb.com@evil.com/calendar/ical/1.ics https://localhost/calendar/ical/1.ics
       https://www.airbnb.com/calendar/ical/../../rooms/1.ics n’importe].each do |bad|
      expect(Airbnb::Feed.valid_url?(bad)).to be(false), bad
    end
  end

  it "ne relit qu'un calendrier qui date", queue_adapter: :test do
    lodging

    expect { SyncAirbnbJob.request! }.to have_enqueued_job(SyncAirbnbJob).with([lodging.id])
    expect { SyncAirbnbJob.request! }.not_to have_enqueued_job(SyncAirbnbJob)
    travel 31.minutes
    expect { SyncAirbnbJob.request! }.to have_enqueued_job(SyncAirbnbJob)
  end
end
