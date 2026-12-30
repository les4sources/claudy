require "rails_helper"
require Rails.root.join("spec/support/stay_sheet_helpers")

# Bug du 2026-09-08 : « je clique sur OK sur l'activité d'un séjour, dans la
# modale séjour, et il ne se passe rien ».
#
# Les échecs (validation, activité d'un autre porteur, créneau introuvable)
# répondaient `head 422/404` sans corps. Tout geste fait depuis la fiche renvoie
# désormais son message, et la fiche à jour à qui peut la lire.
RSpec.describe "ExperienceBookings — retour visible dans la modale séjour", type: :request do
  include StaySheetHelpers
  include Devise::Test::IntegrationHelpers

  let(:customer) { Customer.create!(email: "retour@example.com", customer_type: "individual") }
  let(:stay)     { Stay.create!(customer: customer, arrival_date: Date.today + 20, departure_date: Date.today + 22) }

  let(:porteur_a) { Human.create!(name: "Porteuse A", email: "a@example.com") }
  let(:user_a)    { User.create!(email: "a@example.com", password: "password123", human: porteur_a, restricted_to_experiences: true) }
  let(:exp_a)     { Experience.create!(name: "Balade ânes", human: porteur_a, fixed_price_cents: 4000, price_cents: 1500) }
  let(:avail_a)   { ExperienceAvailability.create!(experience: exp_a, available_on: Date.today + 21, starts_at: "10:00") }

  let(:porteur_b) { Human.create!(name: "Porteur B", email: "b@example.com") }
  let(:user_b)    { User.create!(email: "b@example.com", password: "password123", human: porteur_b, restricted_to_experiences: true) }
  let(:exp_b)     { Experience.create!(name: "Poterie", human: porteur_b, price_cents: 2000) }
  let(:avail_b)   { ExperienceAvailability.create!(experience: exp_b, available_on: Date.today + 21, starts_at: "14:00") }

  # Compte accueil (sans `human`) = admin global.
  let(:admin) { User.create!(email: "staff@les4sources.be", password: "password123") }


  describe "PATCH (bouton OK)" do
    let!(:booking) { ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 2, status: "pending") }

    it "confirme l'enregistrement dans la fiche, même quand rien ne change à l'écran" do
      sign_in admin
      patch experience_booking_path(booking), params: { experience_booking: { participants: 2 } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Activité enregistrée : 2 participant(s)")
      expect(sheet_alert).to be_nil
    end

    it "affiche l'erreur de validation dans la fiche au lieu d'un 422 muet" do
      sign_in admin
      patch experience_booking_path(booking), params: { experience_booking: { participants: "" } }, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(sheet_alert).to be_present
      expect(booking.reload.participants).to eq(2)
    end

    # L'exemple qui vérifiait ici que le panneau du séjour et son message
    # d'explication partaient à `user_a` a été RETIRÉ : depuis cette PR, `user_a`
    # est un compte cloisonné, et lui rendre le panneau lui livrerait le total du
    # séjour, l'encaissé et le solde dû — d'un séjour qu'il ne peut pas ouvrir.
    # Le cas est désormais couvert juste en dessous, avec la bonne attente.

    # Le compte cloisonné n'a pas accès à la fiche séjour : le panneau, qui porte
    # le total du séjour, l'encaissé et le solde dû, ne doit jamais lui parvenir —
    # pas même par un appel direct en Turbo Stream.
    it "ne livre RIEN du séjour à un compte cloisonné" do
      restreint = User.create!(email: "cloisonne@example.com", password: "password123",
                               human: porteur_a, restricted_to_experiences: true)
      target = ExperienceBooking.create!(experience_availability: avail_b, stay: stay, participants: 1, status: "pending")
      sign_in restreint
      patch experience_booking_path(target), params: { experience_booking: { participants: 9 } }, as: :json

      expect(response).to have_http_status(:not_found)
      expect(response.body).to be_blank
      expect(target.reload.participants).to eq(1)
    end

    it "reste un 404 nu pour un id inexistant" do
      sign_in admin
      patch experience_booking_path(id: 999_999), params: { experience_booking: { participants: 3 } }, as: :json

      expect(response).to have_http_status(:not_found)
      expect(response.body).to be_blank
    end

    it "sert toujours la redirection HTML aux clients sans Turbo" do
      sign_in admin
      patch experience_booking_path(booking), params: { experience_booking: { participants: 4 } }

      expect(response).to redirect_to(stay_path(stay))
      expect(booking.reload.participants).to eq(4)
    end
  end

  describe "POST (Ajouter l'activité)" do
    before { sign_in admin }

    it "confirme l'ajout dans la fiche" do
      post stay_experience_bookings_path(stay),
           params: { experience_booking: { experience_id: avail_a.experience_id, available_on: avail_a.available_on, starts_at: avail_a.starts_at, participants: 2, status: "pending" } },
           as: :json

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("ajoutée au séjour")
    end

    it "affiche l'erreur dans la fiche quand l'ajout est invalide" do
      post stay_experience_bookings_path(stay),
           params: { experience_booking: { experience_id: avail_a.experience_id, available_on: avail_a.available_on, starts_at: avail_a.starts_at, participants: 0, status: "pending" } },
           as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(sheet_alert).to be_present
      expect(stay.experience_bookings.count).to eq(0)
    end

    it "dit que l'activité est introuvable au lieu d'un 404 muet" do
      post stay_experience_bookings_path(stay),
           params: { experience_booking: { experience_id: 999_999, participants: 1, status: "pending" } },
           as: :json

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("Activité introuvable.")
    end
  end

  describe "DELETE (Retirer)" do
    it "confirme le retrait dans la fiche" do
      booking = ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 2, status: "confirmed")
      sign_in admin
      delete experience_booking_path(booking), as: :json

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("retirée du séjour")
      expect(booking.reload.status).to eq("cancelled")
    end
  end
end
