require "rails_helper"
require Rails.root.join("spec/support/stay_sheet_helpers")

# Epic #55 — Phase 6 : CRUD admin d'une activité SUR un séjour.
#   - ajout (choix explicite du statut initial pending vs confirmed),
#   - édition du nombre de participants,
#   - retrait (bascule en `cancelled`),
#   - impact immédiat sur le total du séjour et sur l'exigible,
#   - respect du cloisonnement porteur (mêmes portées que Phase 2).
RSpec.describe "ExperienceBookings — CRUD admin sur un séjour", type: :request do
  include StaySheetHelpers
  include Devise::Test::IntegrationHelpers

  let(:customer) { Customer.create!(email: "client@example.com", customer_type: "individual") }
  let(:stay)     { Stay.create!(customer: customer, arrival_date: Date.today + 20, departure_date: Date.today + 22) }

  # Porteuse A + son compte + une activité tarifée (40 € + 15 €/pers).
  let(:porteur_a) { Human.create!(name: "Porteuse A", email: "a@example.com") }
  let(:user_a)    { User.create!(email: "a@example.com", password: "password123", human: porteur_a, restricted_to_experiences: true) }
  let(:exp_a)     { Experience.create!(name: "Balade ânes", human: porteur_a, fixed_price_cents: 4000, price_cents: 1500) }
  let(:avail_a)   { ExperienceAvailability.create!(experience: exp_a, available_on: Date.today + 21, starts_at: "10:00") }

  # Porteur B + son compte + son créneau (pour prouver le cloisonnement).
  let(:porteur_b) { Human.create!(name: "Porteur B", email: "b@example.com") }
  let(:user_b)    { User.create!(email: "b@example.com", password: "password123", human: porteur_b, restricted_to_experiences: true) }
  let(:exp_b)     { Experience.create!(name: "Poterie", human: porteur_b, price_cents: 2000) }
  let(:avail_b)   { ExperienceAvailability.create!(experience: exp_b, available_on: Date.today + 21, starts_at: "14:00") }

  # Compte staff/accueil (sans `human`) = admin global.
  let(:admin) { User.create!(email: "staff@les4sources.be", password: "password123") }

  describe "GET /stays/:id (section activités de la modale)" do
    it "affiche le formulaire d'ajout et liste les activités actives" do
      ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 2, status: "confirmed")
      sign_in admin

      activities = sheet_of(stay)["activities"]
      expect(activities["bookings"].map { |booking| booking["name"] }).to eq(["Balade ânes"])
      expect(activities["catalogue"].pluck("label")).to include("Balade ânes")
    end

    it "montre l'avatar de qui tient l'activité, son prénom en bulle" do
      ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 2, status: "confirmed")
      sign_in admin
      carrier = -> { sheet_of(stay)["activities"]["bookings"].sole["carrier"]["name"] }
      expect(carrier.call).to eq("Porteuse A")

      remplacant = Human.create!(name: "Remplaçant", email: "r@example.com")
      ExperienceBooking.last.update!(performed_by: remplacant)
      expect(carrier.call).to eq("Remplaçant")
    end
  end

  describe "POST /stays/:stay_id/experience_bookings (ajout)" do
    it "ajoute une activité PENDING : elle compte dans le total mais n'est PAS exigible" do
      sign_in admin
      expect {
        post stay_experience_bookings_path(stay), params: {
          experience_booking: { experience_id: avail_a.experience_id, available_on: avail_a.available_on, starts_at: avail_a.starts_at, participants: 2, status: "pending" }
        }
      }.to change(ExperienceBooking, :count).by(1)

      booking = ExperienceBooking.last
      expect(booking).to be_pending
      expect(booking.participants).to eq(2)

      stay.reload
      # 4000 (forfait) + 1500 × 2 = 7000, comptée dans le TOTAL prévu…
      expect(stay.total_amount_cents).to eq(7000)
      # …mais retirée de l'EXIGIBLE tant qu'elle n'est pas validée (Phase 3).
      expect(stay.payable_amount_cents).to eq(0)
    end

    it "ajoute une activité CONFIRMED : elle devient immédiatement exigible" do
      sign_in admin
      post stay_experience_bookings_path(stay), params: {
        experience_booking: { experience_id: avail_a.experience_id, available_on: avail_a.available_on, starts_at: avail_a.starts_at, participants: 2, status: "confirmed" }
      }

      expect(ExperienceBooking.last).to be_confirmed
      stay.reload
      expect(stay.total_amount_cents).to eq(7000)
      # Validée par l'admin → court-circuite la validation porteur → exigible.
      expect(stay.payable_amount_cents).to eq(7000)
    end

    it "respecte le statut choisi par l'admin (pas de statut imposé d'office)" do
      sign_in admin
      post stay_experience_bookings_path(stay), params: {
        experience_booking: { experience_id: avail_a.experience_id, available_on: avail_a.available_on, starts_at: avail_a.starts_at, participants: 1, status: "confirmed" }
      }
      expect(ExperienceBooking.last).to be_confirmed
    end

    it "un porteur ne peut PAS ajouter sur le créneau d'un AUTRE porteur" do
      sign_in user_a
      expect {
        post stay_experience_bookings_path(stay), params: {
          experience_booking: { experience_id: avail_b.experience_id, available_on: avail_b.available_on, starts_at: avail_b.starts_at, participants: 1, status: "confirmed" }
        }
      }.not_to change(ExperienceBooking, :count)
    end

    # Un compte « accès restreint aux activités » vit sur son planning : la fiche
    # séjour ne fait pas partie de son allowlist (`BaseController`), il est
    # renvoyé vers ses activités sans rien créer — même sur SON propre créneau.
    it "un porteur restreint est renvoyé vers son planning, sans ajout" do
      sign_in user_a
      expect {
        post stay_experience_bookings_path(stay), params: {
          experience_booking: { experience_id: avail_a.experience_id, available_on: avail_a.available_on, starts_at: avail_a.starts_at, participants: 3, status: "pending" }
        }
      }.not_to change(ExperienceBooking, :count)
      expect(response).to redirect_to(experiences_path)
    end

    it "un membre d'équipe lié à un Human, non restreint, ajoute sur le créneau d'un autre porteur" do
      membre = User.create!(email: "membre@les4sources.be", password: "password123",
                            human: Human.create!(name: "Membre", email: "membre@les4sources.be"))
      sign_in membre
      expect {
        post stay_experience_bookings_path(stay), params: {
          experience_booking: { experience_id: avail_b.experience_id, available_on: avail_b.available_on, starts_at: avail_b.starts_at, participants: 3, status: "pending" }
        }
      }.to change(ExperienceBooking, :count).by(1)
    end
  end

  describe "PATCH /experience_bookings/:id (édition des participants)" do
    it "modifie le nombre de participants et recalcule le total" do
      booking = ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 2, status: "confirmed")
      stay.recompute_aggregates!
      expect(stay.reload.total_amount_cents).to eq(7000)

      sign_in admin
      patch experience_booking_path(booking), params: { experience_booking: { participants: 5 } }

      expect(booking.reload.participants).to eq(5)
      # 4000 + 1500 × 5 = 11500
      expect(stay.reload.total_amount_cents).to eq(11500)
    end

    # Durée effective (Michael, 2026-10-23) : elle se saisit à côté des
    # participants, et c'est elle qui paie le porteur.
    it "enregistre la durée effective à côté des participants, et la rémunération suit" do
      exp_a.update!(duration_hours: 2, carrier_hourly_rate: "30")
      booking = ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 10, status: "confirmed")
      expect(booking.carrier_fee_cents).to eq(6_000)
      sign_in admin

      expect(sheet_of(stay)["activities"]["bookings"].sole["duration"]).to eq("2h")

      patch experience_booking_path(booking),
            params: { experience_booking: { participants: 10, effective_duration: "1h30" } }, as: :json

      expect(booking.reload).to have_attributes(duration_minutes: 90, carrier_fee_cents: 4_500)
      expect(sheet_notice).to include("1h30 (durée standard 2h)", "porteur : 45 €")
      expect(sheet["activities"]["bookings"].sole).to include("adjusted" => "1h30 prestées", "standard" => "2h")
    end

    it "un porteur restreint ne change pas la durée (elle fait sa rémunération)" do
      exp_a.update!(duration_hours: 2)
      booking = ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 2, status: "confirmed")
      sign_in user_a
      patch experience_booking_path(booking), params: { experience_booking: { participants: 3, effective_duration: "1h" } }
      expect(booking.reload).to have_attributes(participants: 3, duration_minutes: nil)
    end

    it "un porteur ne peut pas éditer l'activité d'un autre porteur" do
      target = ExperienceBooking.create!(experience_availability: avail_b, stay: stay, participants: 1, status: "pending")
      sign_in user_a
      patch experience_booking_path(target), params: { experience_booking: { participants: 9 } }
      expect(target.reload.participants).to eq(1)
    end

    # Règle du 2026-09-08 : le cloisonnement suit l'interrupteur « accès restreint
    # aux activités », plus le simple rattachement à un Human. Un membre de
    # l'équipe qui porte ses propres activités (Michael) édite celles des autres.
    it "un membre d'équipe lié à un Human mais NON restreint édite l'activité d'un autre porteur" do
      target = ExperienceBooking.create!(experience_availability: avail_b, stay: stay, participants: 1, status: "pending")
      membre = User.create!(email: "membre@les4sources.be", password: "password123",
                            human: Human.create!(name: "Membre", email: "membre@les4sources.be"))
      sign_in membre
      patch experience_booking_path(target), params: { experience_booking: { participants: 4 } }
      expect(target.reload.participants).to eq(4)
    end
  end

  describe "DELETE /experience_bookings/:id (retrait)" do
    it "retire l'activité (bascule en cancelled) et la sort du total" do
      booking = ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 2, status: "confirmed")
      stay.recompute_aggregates!
      expect(stay.reload.total_amount_cents).to eq(7000)

      sign_in admin
      delete experience_booking_path(booking)

      expect(booking.reload).to be_cancelled
      expect(stay.reload.total_amount_cents).to eq(0)
    end

    it "un porteur ne peut pas retirer l'activité d'un autre porteur" do
      target = ExperienceBooking.create!(experience_availability: avail_b, stay: stay, participants: 1, status: "confirmed")
      sign_in user_a
      delete experience_booking_path(target)
      expect(target.reload).not_to be_cancelled
    end
  end

  # Rétablir une activité retirée par erreur (Michael, 2026-10-19).
  describe "PATCH /experience_bookings/:id/restore (rétablir)" do
    it "montre l'activité retirée sur la fiche, la rétablit sans email, et le total suit" do
      booking = ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 2, status: "confirmed")
      booking.update!(status: "cancelled")
      stay.recompute_aggregates!
      sign_in admin

      expect(sheet_of(stay)["activities"]["removed"].sole["restoreUrl"]).to eq(restore_experience_booking_path(booking))

      ActionMailer::Base.deliveries.clear
      patch restore_experience_booking_path(booking), as: :json

      expect(booking.reload).to be_confirmed
      expect(stay.reload.total_amount_cents).to eq(7000)
      expect(sheet_notice).to include("rétablie")
      expect(sheet["activities"]).to include("removed" => [])
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "un porteur ne peut pas rétablir l'activité d'un autre porteur" do
      target = ExperienceBooking.create!(experience_availability: avail_b, stay: stay, participants: 1, status: "cancelled")
      sign_in user_a
      patch restore_experience_booking_path(target)
      expect(target.reload).to be_cancelled
    end
  end
end
