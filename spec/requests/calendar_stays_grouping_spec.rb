require "rails_helper"

# Epic #66, Phase 4 — Le calendrier racine bascule sur les SÉJOURS : il regroupe
# et colore les occupations PAR `stay_id` (couleur stable par séjour, style
# inline), tout en gardant UN BLOC PAR RESSOURCE occupée (chambre / espace /
# camping-van) — ce qui préserve la représentation qui porte le veto Grand-Duc.
RSpec.describe "Calendrier — regroupement par séjour (epic #66, Phase 4)", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include Devise::Test::IntegrationHelpers

  let(:user)    { User.create!(email: "agent@les4sources.be", password: "password123") }
  let(:lodging) { Lodging.create!(name: "La Hulotte", price_night_cents: 48_500) }
  let(:room) do
    r = Room.create!(name: "Chambre 1", level: 1)
    lodging.rooms << r
    r
  end
  let(:space) { Space.create!(name: "Grande Salle", capacity: 5) }

  before { sign_in user }

  # Le calendrier racine montre le mois courant, et ces specs réservent au
  # « vendredi qui vient » : en fin de mois, il tombe hors de la grille (le
  # 30 octobre 2026, le vendredi suivant est le 6 novembre). Un mercredi en
  # milieu de mois garde ce vendredi dans le mois affiché.
  around { |example| travel_to(Time.zone.local(2026, 10, 14, 10)) { example.run } }

  # Teinte attendue pour un séjour — même formule que CalendarHelper.
  def hue_for(stay_id)
    ((stay_id * CalendarHelper::GOLDEN_ANGLE) % 360).round
  end

  # Booking confirmé + ses réservations jour par jour + son Stay (via le service
  # d'attachement réel, comme en production admin/OTA).
  def stay_with_lodging(from:, to:, group: "Groupe Hébergement")
    booking = Booking.create!(firstname: "Alex", group_name: group, lodging: lodging,
                              from_date: from, to_date: to, adults: 2, children: 0, babies: 0,
                              status: "confirmed", booking_type: "lodging", price_cents: 0)
    (from...to).each { |date| Reservation.create!(booking: booking, room: room, date: date) }
    stay = Stays::EnsureForBooking.call(booking)
    [stay, booking]
  end

  describe "vue Sourciers (anti-régression)" do
    it "reste inchangée — aucun regroupement séjour n'y fuit" do
      from = Date.today.next_occurring(:friday)
      stay_with_lodging(from: from, to: from + 1)

      get "/sourciers/agenda"

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("data-booking-day-entry")
      expect(response.body).not_to include("data-camping-booking-entry")
    end
  end
end
