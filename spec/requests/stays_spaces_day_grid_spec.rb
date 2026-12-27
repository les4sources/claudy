require "rails_helper"
require Rails.root.join("spec/support/stay_form_helpers")

# Epic #234, Phase 1 — la grille « Espaces » couvre chaque JOUR du séjour, du
# jour d'arrivée au jour de DÉPART INCLUS.
#
# Cas réel (Michael, 2026-09-06) : un groupe vient du lundi au vendredi, dort 4
# nuits dans la Hulotte et réserve la Petite Salle les 5 jours. Le formulaire
# n'avait pas de colonne le vendredi, et une réservation d'espace datée du jour
# du départ était JETÉE au premier enregistrement du formulaire d'édition.
#
# Les grilles à la NUIT (hébergement, camping, van, hamac) gardent [arrivée,
# départ) — on ne dort pas la nuit du départ.
RSpec.describe "Séjours — grille Espaces par jour (epic #234, Phase 1)", type: :request, inertia: true do
  include StayFormHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "admin-jours@les4sources.be", password: "password123") }
  before { sign_in user }

  let!(:lodging) do
    l = Lodging.create!(name: "La Hulotte", summary: "gîte")
    l.rooms << Room.create!(name: "Chambre 1", code: "CH1", level: 1)
    l
  end
  let!(:petite_salle) { Space.create!(name: "Petite Salle", code: "SAU", capacity: 1) }

  # Ancré sur un LUNDI : le barème des salles distingue semaine et week-end, et
  # le cas de l'issue est précisément « lundi → vendredi ».
  let(:lundi)    { (Date.today + 30).next_occurring(:monday) }
  let(:vendredi) { lundi + 4 }

  def base_params(overrides = {})
    {
      stay: {
        customer_mode: "new",
        new_customer: { first_name: "Groupe", last_name: "Semaine", email: "groupe@example.com" },
        arrival_date: lundi.iso8601, departure_date: vendredi.iso8601,
        adults: 2, children: 0, dogs_count: 0,
        lodging_id: lodging.id, status: "confirmed"
      }.merge(overrides)
    }
  end

  # 5 colonnes : lundi, mardi, mercredi, jeudi, vendredi.
  def cinq_journees
    { petite_salle: %w[journee journee journee journee journee] }
  end

  describe "POST /stays — la salle se réserve jusqu'au jour du départ" do
    it "crée 5 SpaceReservation, dont une le vendredi" do
      post stays_path, params: base_params(space_slots: cinq_journees)

      stay = Stay.order(:created_at).last
      sb = stay.stay_items.where(bookable_type: "SpaceBooking").first.bookable
      expect(sb.space_reservations.count).to eq(5)
      expect(sb.space_reservations.map(&:date).sort).to eq((lundi..vendredi).to_a)
      expect(sb.space_reservations.find_by(date: vendredi).duration).to eq("day")
    end

    it "rend la salle indisponible le jour du départ" do
      post stays_path, params: base_params(space_slots: cinq_journees)

      expect(petite_salle.reload.available_on?(vendredi)).to be(false)
      expect(petite_salle.available_on?(vendredi + 1)).to be(true)
    end

    # `Stay#recompute_aggregates!` dérive la fenêtre du séjour des réservables :
    # un espace le jour du départ ne doit pas la décaler.
    it "ne décale pas la fenêtre du séjour" do
      post stays_path, params: base_params(space_slots: cinq_journees)

      stay = Stay.order(:created_at).last
      expect(stay.arrival_date).to eq(lundi)
      expect(stay.departure_date).to eq(vendredi)
    end

    it "réserve la salle sur un séjour à la journée (0 nuit)" do
      post stays_path, params: base_params(
        lodging_id: "", departure_date: lundi.iso8601,
        space_slots: { petite_salle: %w[journee] }
      )

      stay = Stay.order(:created_at).last
      sb = stay.stay_items.where(bookable_type: "SpaceBooking").first.bookable
      expect(sb.space_reservations.map(&:date)).to eq([lundi])
    end
  end

  describe "édition — la réservation du jour du départ SURVIT" do
    it "conserve les 5 réservations après un aller-retour edit → patch" do
      post stays_path, params: base_params(space_slots: cinq_journees)
      stay = Stay.order(:created_at).last
      expect(stay.stay_items.where(bookable_type: "SpaceBooking").first.bookable.space_reservations.count).to eq(5)

      # Le formulaire d'édition reconstruit la grille depuis les SpaceReservation…
      expect(form_of(stay)[:initial]["spaces"][1]).to eq(cinq_journees[:petite_salle])

      # …et un enregistrement SANS modification ne doit rien perdre.
      patch stay_path(stay), params: {
        stay: {
          customer_mode: "existing", customer_id: stay.customer_id, new_customer: {},
          arrival_date: lundi.iso8601, departure_date: vendredi.iso8601,
          adults: 2, children: 0, dogs_count: 0,
          lodging_id: lodging.id, status: "confirmed",
          space_slots: cinq_journees
        }
      }

      stay.reload
      sb = stay.stay_items.where(bookable_type: "SpaceBooking").first.bookable
      expect(sb.space_reservations.count).to eq(5)
      expect(sb.space_reservations.map(&:date)).to include(vendredi)
    end

    # Cas de l'import : la ligne existe en base, le formulaire la voit désormais.
    it "préremplit la grille avec une réservation datée du jour du départ" do
      post stays_path, params: base_params(space_slots: { petite_salle: ["", "", "", "", "journee"] })
      stay = Stay.order(:created_at).last

      expect(form_of(stay)[:initial]["spaces"][1]).to eq(["", "", "", "", "journee"])
    end
  end

  describe "devis" do
    it "facture les 5 journées au forfait 5 jours, jour du départ compris" do
      # Phase 2 : la journée du vendredi est de la grille SEMAINE, et une suite
      # de cinq journées vaut le forfait « 5 jours » du site — 525 €, contre
      # 5 × 140 € = 700 € à l'unité.
      post stays_path, params: base_params(lodging_id: "", space_slots: cinq_journees)

      stay = Stay.order(:created_at).last
      expect(stay.total_amount_cents)
        .to eq(Pricing::Catalog.hall_package_cents("petite_salle", "cinq_jours"))
      expect(stay.total_amount_cents).to eq(52_500)
    end
  end
end
