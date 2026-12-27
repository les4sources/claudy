require "rails_helper"
require Rails.root.join("spec/support/stay_form_helpers")

# Le formulaire d'un séjour redemande à chaque changement les nuits libres, les
# créneaux d'activité et le devis (`POST /stays/quote`, `Stays::FormLive`).
# Demande de Michael (2026-07-27) : « tout changement dans le formulaire doit
# provoquer des changements cohérents dans la composition possible ».
RSpec.describe "Stays — le formulaire pendant la saisie", type: :request do
  include Devise::Test::IntegrationHelpers
  include StayFormHelpers

  let(:user) { User.create!(email: "admin-saisie@les4sources.be", password: "password123") }
  before { sign_in user }

  let!(:hulotte) do
    Lodging.create!(name: "La Hulotte", price_night_cents: 48_500).tap { |lodging| lodging.rooms << Room.create!(name: "Chambre 1", level: 1) }
  end
  let(:room) { hulotte.rooms.first }

  # Ancré sur un LUNDI : le barème dépend du jour de chaque nuit (epic #260).
  let(:arrival)   { (Date.current + 30).next_occurring(:monday) }
  let(:departure) { arrival + 2 }

  def live(exclude: nil, **overrides)
    live_form({ stay: { customer_mode: "new", arrival_date: arrival.iso8601, departure_date: departure.iso8601,
                        adults: 2, children: 0, dogs_count: 0 }.merge(overrides) }, exclude: exclude)
  end

  def quote(**overrides) = live(**overrides)["quote"]
  def nights(count = 2) = { lodging_night_ids: [hulotte.id.to_s] * count }

  def occupy(from, to)
    booking = Booking.create!(firstname: "Occ", from_date: from, to_date: to, adults: 1, status: "confirmed")
    (from...to).each { |date| Reservation.create!(booking: booking, room: room, date: date) }
  end

  describe "les nuits libres" do
    def free(...) = live(...)["freeNights"][hulotte.id.to_s]

    it "suivent les dates : une valeur par nuit, départ exclu" do
      expect(free).to eq([true, true])
      expect(free(departure_date: (arrival + 5).iso8601).size).to eq(5)
    end

    it "disent quelle nuit est prise, ou fermée" do
      occupy(arrival + 1, arrival + 2)
      expect(free).to eq([true, false])

      Unavailability.create!(lodging: hulotte, date: arrival)
      expect(free).to eq([false, false])
    end

    # Une arrivée le jour d'un départ (issue #94).
    it "laissent libre une rotation dos à dos" do
      occupy(departure, departure + 2)
      expect(free).to eq([true, true])
    end

    it "se taisent sans dates, ou quand le départ précède l'arrivée" do
      expect(live(arrival_date: "")["freeNights"]).to eq({})
      expect(live(departure_date: (arrival - 1).iso8601)["freeNights"]).to eq({})
    end

    it "ne comptent pas les réservations du séjour qu'on modifie" do
      draft = Reservations::Draft.new(lodging_id: hulotte.id, arrival_date: arrival, departure_date: departure,
                                      adults: 2, first_name: "Ed", last_name: "Ité", email: "ed@example.com")
      stay = Reservations::Builder.new(draft: draft, admin: true, status: "confirmed", source: "manual").tap(&:run!).stay

      expect(free).to eq([false, false])
      expect(free(exclude: stay.id)).to eq([true, true])
      expect(form_of(stay)[:live]["freeNights"][hulotte.id.to_s]).to eq([true, true])
    end
  end

  describe "les créneaux d'activité" do
    let(:climbing) { Experience.create!(name: "Grimpe dans les arbres", fixed_price_cents: 0, price_cents: 3_000) }
    let!(:inside)  { ExperienceAvailability.create!(experience: climbing, available_on: arrival + 1, starts_at: "10:00") }
    let!(:outside) { ExperienceAvailability.create!(experience: climbing, available_on: departure + 10, starts_at: "10:00") }

    def offered(...) = live(...)["activities"].map { |slot| slot["id"] }

    it "sont ceux du séjour, et suivent ses dates" do
      expect(offered).to eq([inside.id])
      expect(offered(departure_date: (departure + 20).iso8601)).to eq([inside.id, outside.id])
    end

    # Sans lui, raccourcir un séjour annulerait une activité sans le dire.
    it "gardent celui qui est déjà retenu, même hors des dates" do
      expect(offered(experiences: [{ availability_id: outside.id, participants: "4" }])).to eq([inside.id, outside.id])
      expect(offered(experiences: [{ availability_id: outside.id, participants: "0" }])).to eq([inside.id])
    end
  end

  describe "le devis" do
    it "est à zéro tant que rien n'est choisi, même sans dates" do
      expect(quote["totalCents"]).to eq(0)
      expect(quote(arrival_date: "", departure_date: "")).to include("totalCents" => 0, "lines" => [])
    end

    it "chiffre le gîte nuit par nuit et propose l'acompte" do
      result = quote(**nights)
      expect(result["totalCents"]).to eq(80_000)
      expect(result["depositCents"]).to be_between(1, 80_000)
      expect(result["lines"].map { |line| line["amountCents"] }).to eq([40_000, 40_000])
      expect(result["lines"].first["label"]).to include("La Hulotte")
      expect(quote(**nights(3).merge(departure_date: (arrival + 3).iso8601))["totalCents"]).to be > 80_000
    end

    it "ajoute l'espace, noté dans la grille ou en ligne" do
      expect(quote(**nights.merge(space_slots: { grande_salle: ["journee", "", ""] }))["totalCents"]).to eq(109_000)
      expect(quote(**nights.merge(halls: [{ kind: "grande_salle", date: arrival.iso8601, period: "journee" }]))["totalCents"]).to eq(109_000)
    end

    it "date la ligne d'un espace le jour du départ, sans parler de nuit" do
      label = quote(space_slots: { petite_salle: ["", "", "journee"] })["lines"].sole["label"]
      expect(label).to include("Petite Salle")
      expect(label).not_to include("nuit")
    end

    it "ajoute le chien et les hamacs" do
      expect(quote(**nights.merge(dogs_count: 1))).to include("totalCents" => 85_000, "lines" => include(a_hash_including("label" => a_string_including("Supplément chien"))))
      expect(quote(**nights.merge(per_night_resources: { hamac_simple: %w[1 1] }))["totalCents"]).to eq(82_000)
    end

    it "compte les campeurs par personne et par nuit" do
      expect(quote(per_night_resources: { tente: %w[3 3] })["totalCents"]).to eq(4_500)
      expect(quote(per_night_resources: { tente: %w[6 6] })["totalCents"]).to eq(9_000)
    end
  end
end
