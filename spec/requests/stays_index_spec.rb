require "rails_helper"

# Index admin des séjours (epic #81) — le séjour est le point d'entrée unique :
# un trimestre à la fois, avec des filtres légers.
RSpec.describe "Index Séjours (/stays)", type: :request, inertia: true do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-index@les4sources.be", password: "password123") }
  before { sign_in user }

  # Crée un séjour daté rattaché à un client distinct (email unique obligatoire).
  def create_stay(email:, arrival:, departure:, total_cents: 0, first: "Jean", last: "Test")
    customer = Customer.create!(email: email, first_name: first, last_name: last)
    Stay.create!(
      customer:           customer,
      source:             "manual",
      status:             "pending",
      arrival_date:       arrival,
      departure_date:     departure,
      total_amount_cents: total_cents
    )
  end

  describe "garde Devise" do
    it "redirige un visiteur non authentifié vers sign_in" do
      sign_out user
      get stays_path(status: "all")
      expect(response).to redirect_to("/users/sign_in")
    end
  end

  describe "rendu et contenu de gestion" do
    let!(:stay) do
      create_stay(email: "cliente@example.com", first: "Alice", last: "Durand",
                  arrival: Date.today.beginning_of_quarter + 5, departure: Date.today.beginning_of_quarter + 7,
                  total_cents: 12_345)
    end

    it "répond 200 et affiche client et total" do
      get stays_path(status: "all")
      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("stays/index")
      expect(inertia.props[:stays].sole).to include("name" => "Alice Durand", "email" => "cliente@example.com", "totalCents" => 12_345)
    end

    it "garde un chemin vers les anciennes réservations" do
      get stays_path(status: "all")
      expect(inertia.props[:urls]).to include("bookings" => bookings_path, "spaceBookings" => space_bookings_path)
    end
  end

  # Les espaces se lisent séjour par séjour : sans préchargement, chaque séjour
  # avec une salle coûtait deux requêtes (Sentry CLAUDY-7C et 7P).
  describe "nombre de requêtes" do
    def create_hall_stay(index)
      start = Date.current.beginning_of_quarter + index.days
      stay = create_stay(email: "salle#{index}@example.com", arrival: start, departure: start)
      booking = SpaceBooking.create!(firstname: "Salle", lastname: "Test", phone: "000000", email: "salle#{index}@example.com",
                                     status: "confirmed", from_date: start, to_date: start)
      SpaceReservation.create!(space_booking: booking, space: space, date: start, duration: "day")
      StayItem.create!(stay: stay, bookable: booking)
    end

    def space_queries
      count = 0
      counter = ->(*, payload) { count += 1 if payload[:sql].match?(/FROM "(spaces|space_reservations)"/) }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get stays_path(status: "all") }
      count
    end

    let(:space) { Space.create!(name: "Grande salle", code: "grande-salle-index") }

    it "ne grandit pas avec le nombre de séjours qui ont une salle" do
      3.times { |index| create_hall_stay(index) }

      expect(space_queries).to eq(2)
      expect(inertia.props[:stays].map { |row| row["composition"] }).to all(eq(["hall"]))
    end
  end

  # Le trimestre EST la page (Michael 2026-07-26) : plus de découpe par nombre.
  describe "pagination trimestrielle" do
    let(:trimestre) { Date.today.beginning_of_quarter }

    before do
      # 31 séjours dans le trimestre courant : tous doivent tenir sur une page.
      31.times do |i|
        create_stay(email: "p#{i}@example.com",
                    arrival: trimestre + i.days, departure: trimestre + i.days + 1)
      end
      # Un séjour du trimestre SUIVANT, qui ne doit pas apparaître.
      create_stay(email: "suivant@example.com", first: "Trimestre", last: "Suivant",
                  arrival: trimestre + 4.months, departure: trimestre + 4.months + 1.day)
    end

    it "affiche TOUT le trimestre sur une seule page" do
      get stays_path(status: "all")
      expect(response).to have_http_status(:ok)
      expect(inertia.props[:stays].size).to eq(31)
    end

    it "n'affiche pas les séjours d'un autre trimestre" do
      get stays_path(status: "all")
      expect(response.body).not_to include("Trimestre Suivant")
    end

    it "navigue vers un trimestre donné" do
      suivant = trimestre + 3.months
      get stays_path(status: "all", year: suivant.year, quarter: ((suivant.month - 1) / 3) + 1)
      expect(response.body).to include("Trimestre Suivant")
    end
  end

  it "retombe sur le trimestre courant pour des paramètres fantaisistes" do
    get stays_path(status: "all", year: "abc", quarter: "9")

    expect(response).to have_http_status(:ok)
    expect(inertia.props[:period]).to include("year" => Date.today.year, "today" => nil)
  end

  # Statut de facturation (Michael, 2026-10-19) : rien quand la facture n'est
  # pas requise.
  it "dit où en est la facture" do
    debut = Date.today.beginning_of_quarter
    create_stay(email: "a-fournir@example.com", arrival: debut + 2, departure: debut + 4).update!(invoice_status: "requested")
    create_stay(email: "facturee@example.com", arrival: debut + 5, departure: debut + 7).update!(invoice_status: "sent")
    create_stay(email: "sans-facture@example.com", arrival: debut + 8, departure: debut + 9)

    get stays_path(status: "all")

    expect(inertia.props[:stays].to_h { |stay| [stay["email"], stay.dig("invoice", "label")] })
      .to eq("a-fournir@example.com" => "Facture à fournir", "facturee@example.com" => "Facturée", "sans-facture@example.com" => nil)
  end
end
