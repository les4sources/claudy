require "rails_helper"
require "support/airbnb_helpers"

# Paramètres › Hébergements : relier un hébergement à son annonce Airbnb.
RSpec.describe "Hébergements (Paramètres)", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent@les4sources.be", password: "password123") }
  let!(:lodging) { Lodging.create!(name: "La Hulotte") }

  before { sign_in user }

  def save(url) = patch(lodging_path(lodging), params: { lodging: { airbnb_ical_url: url } })

  it "enregistre le lien, lit le calendrier tout de suite, puis l'oublie" do
    stub_airbnb(airbnb_reserved("HMAAA", Date.current + 3, Date.current + 5))
    save(" #{AirbnbHelpers::AIRBNB_ICAL_URL} ")

    expect(flash[:notice]).to include("1 réservation en cours ou à venir")
    get lodgings_path
    expect_inertia.to render_component("lodgings/index")
    expect(inertia.props[:lodgings].sole["airbnb"]).to include("error" => nil, "syncedAt" => be_present)

    save("")
    expect(lodging.reload).to have_attributes(airbnb_ical_url: nil, airbnb_synced_at: nil)
  end

  it "garde le lien mais prévient quand Airbnb ne répond pas" do
    stub_request(:get, AirbnbHelpers::AIRBNB_ICAL_URL).to_return(status: 500)
    save(AirbnbHelpers::AIRBNB_ICAL_URL)

    expect(flash[:alert]).to include("Airbnb a répondu 500")
    expect(lodging.reload.airbnb_ical_url).to be_present
  end

  it "refuse une adresse qui n'est pas un calendrier Airbnb" do
    save("https://example.com/calendar/ical/1.ics")

    follow_redirect!
    expect(inertia.props.dig(:errors, "airbnbIcalUrl") || inertia.props.dig(:errors, "airbnb_ical_url")).to be_present
    expect(lodging.reload.airbnb_ical_url).to be_nil
  end

  it "reste réservé aux Sourciers" do
    user.update!(access_roles: ["kid"])
    get lodgings_path
    expect(response).not_to have_http_status(:ok)
  end
end
