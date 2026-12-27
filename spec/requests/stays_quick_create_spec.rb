require "rails_helper"
require Rails.root.join("spec/support/stay_form_helpers")
require Rails.root.join("spec/support/stay_sheet_helpers")

# Epic #81, Phase 7 — Saisie rapide datée depuis le calendrier + duplication.
#
# A. Le form NEW lit `date`/`space`/`duplicate_from` et se préremplit :
#    - `date`               → arrivée = date, départ = date + 1 (hébergement) ;
#    - `date` + `space=1`   → une ligne d'espace datée, SANS dates de séjour ;
#    - `duplicate_from`     → client + composition du séjour source, dates VIDES.
# B. La modale du calendrier expose un bouton « Dupliquer » vers ce form.
RSpec.describe "Stays — saisie rapide datée & duplication (epic #81, Phase 7)", type: :request, inertia: true do
  include StaySheetHelpers
  include StayFormHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "admin-quick-create@les4sources.be", password: "password123") }
  before { sign_in user }

  let!(:lodging)      { Lodging.create!(name: "La Hulotte", summary: "gîte") }
  let!(:grande_salle) { Space.create!(name: "Grande Salle", capacity: 1) }
  let(:date)          { Date.today + 30 }

  describe "GET /stays/new?date=… — préremplissage hébergement" do
    it "préremplit l'arrivée à la date et le départ au lendemain (1 nuit)" do
      expect(new_form(date: date.iso8601)[:initial]).to include("arrivalDate" => date.iso8601, "departureDate" => (date + 1).iso8601)
    end
  end

  describe "GET /stays/new?date=…&space=1 — préremplissage espace daté" do
    it "ouvre une ligne d'espace datée, SANS dates de séjour" do
      values = new_form(date: date.iso8601, space: 1)[:initial]
      expect(values["halls"].sole).to include("date" => date.iso8601)
      # Une journée sèche n'a pas de nuitée.
      expect(values).to include("arrivalDate" => "", "departureDate" => "")
    end
  end

  describe "GET /stays/new?duplicate_from=… — préremplissage par duplication" do
    let!(:source) do
      draft = Reservations::Draft.new(
        lodging_id:     lodging.id,
        arrival_date:   date,
        departure_date: date + 2,
        adults:         2,
        dogs_count:     0,
        first_name:     "Alice",
        last_name:      "Martin",
        email:          "alice@example.com",
        phone:          "0470111222",
        halls:          [{ kind: "grande_salle", date: date.iso8601, period: "journee" }],
        meals:          [{ kind: "buffet_vege", date: date.iso8601, people: 3 }]
      )
      builder = Reservations::Builder.new(draft: draft, admin: true, source: "manual", price_override_cents: 88_800)
      builder.run!
      builder.stay
    end

    it "reprend le client et la composition, mais laisse les dates vides" do
      values = new_form(duplicate_from: source.id)[:initial]
      expect(values["customer"]).to include("id" => source.customer_id, "name" => "Alice Martin")
      expect(values["lodgingNights"]).to eq([lodging.id.to_s] * 2)
      expect(values["spaces"].first.first.presence || values["halls"].sole["kind"]).to be_in(%w[journee grande_salle])
      expect(values["meals"].sole).to include("kind" => "buffet_vege", "people" => "3")
      # Un clone aux mêmes dates surbookerait, et le prix imposé ne se copie pas.
      expect(values).to include("arrivalDate" => "", "departureDate" => "", "priceOverrideCents" => nil)
    end
  end

  describe "GET /stays/new?duplicate_from=…&arrival_date=… — composition recalée" do
    let!(:source) do
      draft = Reservations::Draft.new(
        lodging_id: lodging.id, arrival_date: date, departure_date: date + 2,
        adults: 2, dogs_count: 0,
        first_name: "Alice", last_name: "Martin", email: "alice@example.com", phone: "0470111222",
        meals: [{ kind: "buffet_vege", date: (date + 1).iso8601, people: 3 }]
      )
      builder = Reservations::Builder.new(draft: draft, admin: true, source: "manual")
      builder.run!
      builder.stay
    end

    it "sans arrivée, attend la première date saisie pour recaler la composition" do
      expect(new_form(duplicate_from: source.id)[:copy]).to include("id" => source.id, "dated" => false, "url" => new_stay_path(duplicate_from: source.id))
    end

    it "avec une arrivée, préremplit les dates décalées et la composition" do
      new_day = date + 14
      props = new_form(duplicate_from: source.id, arrival_date: new_day.iso8601)
      expect(props[:copy]["dated"]).to be(true)
      expect(props[:initial]).to include("arrivalDate" => new_day.iso8601, "departureDate" => (new_day + 2).iso8601,
                                         "lodgingNights" => [lodging.id.to_s] * 2)
      expect(props[:initial]["meals"].sole["date"]).to eq((new_day + 1).iso8601)
    end
  end

  describe "modale séjour — bouton Dupliquer" do
    let!(:stay) do
      draft = Reservations::Draft.new(
        lodging_id: lodging.id, arrival_date: date, departure_date: date + 1,
        adults: 2, dogs_count: 0,
        first_name: "Bob", last_name: "Durand", email: "bob@example.com", phone: "0470999888"
      )
      builder = Reservations::Builder.new(draft: draft, admin: true, source: "manual")
      builder.run!
      builder.stay
    end

    it "affiche un lien Dupliquer vers le form NEW prérempli" do
      expect(sheet_of(stay)["actions"]["duplicateUrl"]).to eq(new_stay_path(duplicate_from: stay.id))
    end
  end
end
