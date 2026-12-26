require "rails_helper"

# Fiche client (customers#show) — la liste des séjours affiche, pour chaque
# séjour, LE MONTANT TOTAL et CE QUI LE COMPOSE (hébergement, salle, cuisine, van,
# tente, activité) : un mot par TYPE présent, jamais par occurrence.
RSpec.describe "Customers#show — total + composition des séjours", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin)    { User.create!(email: "compo-fiche@les4sources.be", password: "password123") }
  let(:customer) { Customer.create!(email: "compo-client@example.com", customer_type: "individual", first_name: "Ada", last_name: "Lovelace") }
  let(:lodging)  { Lodging.create!(name: "La Hulotte", price_night_cents: 48_500) }
  # Codes réels de prod (pas les codes des seeds) : salle vs cuisine résolus par
  # motif sur code + nom.
  let(:hall)     { Space.create!(name: "Grande salle", code: "Grande salle", capacity: 40) }
  let(:kitchen)  { Space.create!(name: "Cuisine", code: "Cuisine", capacity: 1) }

  let(:from) { Date.today + 30 }
  let(:to)   { Date.today + 32 }

  let(:porteur)      { Human.create!(name: "Porteuse", email: "porteuse-compo@example.com") }
  let(:experience)   { Experience.create!(name: "Balade ânes", human: porteur, fixed_price_cents: 4000, price_cents: 1500) }
  let(:availability) { ExperienceAvailability.create!(experience: experience, available_on: from + 1, starts_at: "10:00") }

  # Un séjour composite : hébergement + salle + cuisine + tente + van + activité.
  let!(:composite) do
    stay = Stay.create!(customer: customer, source: "manual", status: "confirmed",
                        arrival_date: from, departure_date: to, total_amount_cents: 137_500)

    booking = Booking.create!(firstname: "Ada", lastname: "Lovelace", group_name: "Les Analytiques",
                              lodging: lodging, from_date: from, to_date: to,
                              adults: 3, status: "confirmed", booking_type: "lodging", price_cents: 97_000)
    stay.stay_items.create!(bookable: booking)

    hall_booking = SpaceBooking.create!(firstname: "Ada", group_name: "Les Analytiques",
                                        from_date: from, to_date: from, status: "confirmed", price_cents: 12_000)
    SpaceReservation.create!(space: hall, space_booking: hall_booking, date: from)
    stay.stay_items.create!(bookable: hall_booking)

    kitchen_booking = SpaceBooking.create!(firstname: "Ada", group_name: "Les Analytiques",
                                           from_date: from, to_date: from, status: "confirmed", price_cents: 5_000)
    SpaceReservation.create!(space: kitchen, space_booking: kitchen_booking, date: from)
    stay.stay_items.create!(bookable: kitchen_booking)

    camping = CampingBooking.create!(firstname: "Ada", group_name: "Les Analytiques",
                                     from_date: from, to_date: to, people: 5, kind: "tente",
                                     status: "confirmed", price_cents: 9_000)
    stay.stay_items.create!(bookable: camping)

    van = VanBooking.create!(firstname: "Ada", group_name: "Les Analytiques",
                             from_date: from, to_date: to, vehicles: 2, status: "confirmed", price_cents: 6_000)
    stay.stay_items.create!(bookable: van)

    ExperienceBooking.create!(experience_availability: availability, stay: stay, participants: 4, status: "confirmed")
    stay
  end

  # Un séjour hébergement-seul : uniquement « Hébergement ».
  let!(:lodging_only) do
    stay = Stay.create!(customer: customer, source: "manual", status: "confirmed",
                        arrival_date: from + 10, departure_date: from + 12, total_amount_cents: 48_500)
    booking = Booking.create!(firstname: "Ada", lastname: "Lovelace", group_name: "Solo",
                              lodging: lodging, from_date: from + 10, to_date: from + 12,
                              adults: 2, status: "confirmed", booking_type: "lodging", price_cents: 48_500)
    stay.stay_items.create!(bookable: booking)
    stay
  end

  before { sign_in admin }

  def row(stay) = inertia.props[:upcoming].find { |one| one["id"] == stay.id }

  it "donne le montant total et la composition de chaque séjour" do
    get customer_path(customer)

    expect(row(composite)).to include("totalCents" => 137_500,
                                      "composition" => ["Hébergement", "Salle", "Cuisine", "Van", "Tente", "Activité"])
    expect(row(lodging_only)).to include("totalCents" => 48_500, "composition" => ["Hébergement"])
  end

  describe "activité annulée / refusée" do
    it "ne cite pas l'activité si la seule activité est annulée" do
      dead = Customer.create!(email: "dead-activity@example.com", customer_type: "individual", first_name: "Nulle")
      stay = Stay.create!(customer: dead, source: "manual", status: "confirmed",
                          arrival_date: from, departure_date: to, total_amount_cents: 48_500)
      booking = Booking.create!(firstname: "N", lastname: "N", group_name: "N", lodging: lodging,
                                from_date: from, to_date: to, adults: 1, status: "confirmed",
                                booking_type: "lodging", price_cents: 48_500)
      stay.stay_items.create!(bookable: booking)
      ExperienceBooking.create!(experience_availability: availability, stay: stay, participants: 2, status: "cancelled")

      get customer_path(dead)

      expect(row(stay)).to include("composition" => ["Hébergement"])
    end
  end
end
