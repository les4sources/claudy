require "rails_helper"

RSpec.describe "Reporting — activités", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "reporting-activites@les4sources.be", password: "password123") }

  before { sign_in user }

  it "affiche les activités de l'année, par activité et par mois" do
    customer = Customer.create!(email: "activites-page@example.com", customer_type: "individual")
    stay = Stay.create!(customer: customer, source: "manual", status: "confirmed")
    experience = Experience.create!(name: "Grimpe test", fixed_price_cents: 6_000, price_cents: 0)
    availability = ExperienceAvailability.create!(experience: experience, available_on: Date.new(2026, 5, 21),
                                                  starts_at: "09:30")
    ExperienceBooking.create!(experience_availability: availability, stay: stay, participants: 10, status: "confirmed")

    get activity_reports_path(year: 2026)

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("reports/activities")
    expect(inertia.props[:totals]).to include("bookings" => 1, "participants" => 10, "revenueCents" => 6_000)
    expect(inertia.props[:experiences]).to contain_exactly(include("name" => "Grimpe test", "share" => 100.0, "url" => experience_path(experience)))
    may = inertia.props[:months][4]
    expect(may).to include("label" => "Mai", "totals" => include("bookings" => 1))
  end

  it "reste lisible sur une année sans activité" do
    get activity_reports_path(year: 2019)

    expect(response).to have_http_status(:ok)
    expect(inertia.props[:experiences]).to eq([])
    expect(inertia.props[:months].size).to eq(12)
  end

  it "est accessible depuis la sous-navigation du reporting" do
    get reports_path(year: 2026)

    expect(response.body).to include(activity_reports_path)
  end
end
