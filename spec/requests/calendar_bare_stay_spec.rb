require "rails_helper"

# Séjour sans réservable (Michael, 2026-10-23) : depuis la PR #544, un séjour
# peut naître vide (client + dates). Sans hébergement, espace ni activité, il
# n'avait aucun bloc au calendrier. Il est désormais posé sur ses propres nuits
# [arrivée, départ), ou sur son seul jour s'il tient en une journée.
RSpec.describe "Calendrier — séjour sans réservable", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-sejour-vide@les4sources.be", password: "password123") }
  before { sign_in user }

  let(:day) { Date.today.beginning_of_month + 10 }
  let(:customer) do
    Customers::UpsertByEmail.call(email: "alice@example.com", attrs: { first_name: "Alice", last_name: "Martin" })
  end

  def bare_stay(arrival: day, departure: day + 2, status: "pending")
    Stay.create!(customer: customer, source: "manual", status: status, arrival_date: arrival, departure_date: departure)
  end

  def blocks_of(stay)
    response.body.scan("data-stay-id=\"#{stay.id}\"").size
  end

  it "dessine un seul bloc pour un séjour d'une journée" do
    stay = bare_stay(departure: day)

    get "/", params: { date: day.iso8601 }

    expect(blocks_of(stay)).to eq(1)
  end

  it "ne dessine rien pour un séjour vide annulé" do
    stay = bare_stay(status: "canceled")

    get "/", params: { date: day.iso8601 }

    expect(blocks_of(stay)).to eq(0)
  end

end
