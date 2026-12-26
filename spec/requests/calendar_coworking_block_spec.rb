require "rails_helper"

# Epic #126, Phase 1 — le coworking apparaît au calendrier dans un bloc DISTINCT
# des séjours, et n'est jamais sélectionnable par le mode fusion.
RSpec.describe "Calendrier — bloc coworking", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-cwk@les4sources.be", password: "password123") }
  before { sign_in user }

  def pack_for(name)
    customer = Customer.create!(first_name: name, last_name: "Test",
                                email: "#{name.downcase}@example.com")
    CoworkingPack.create!(customer: customer, days_total: 5, payment_method: "card")
  end

  it "n'affiche aucun bloc coworking un jour sans réservation" do
    day = Date.today.beginning_of_month.next_occurring(:tuesday)

    get "/", params: { start_date: day.to_s }

    expect(agenda_ribbons.to_json).not_to include("Coworking")
  end
end
