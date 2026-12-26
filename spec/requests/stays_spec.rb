require "rails_helper"
require Rails.root.join("spec/support/stay_sheet_helpers")

RSpec.describe "Stays (détails admin)", type: :request do
  include StaySheetHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-stays@les4sources.be", password: "password123") }
  before { sign_in user }

  let(:customer) { Customer.create!(email: "stayshow@example.com", customer_type: "individual") }
  let(:stay) do
    Stay.create!(customer: customer, arrival_date: Date.new(2026, 2, 14),
                 departure_date: Date.new(2026, 2, 15), status: "confirmed", total_amount_cents: 12_000)
  end
  let!(:booking) do
    Booking.create!(firstname: "Jean", lastname: "Dupont", group_name: "Les Amis",
                    from_date: Date.new(2026, 2, 14), to_date: Date.new(2026, 2, 15),
                    adults: 2, status: "confirmed")
  end

  before { stay.stay_items.create!(bookable: booking) }

  describe "GET /stays/:id" do
    it "renders the stay details fragment with French dates" do
      get stay_path(stay)

      expect_inertia.to render_component("stays/show")
      expect(inertia.props[:sheet]).to include("id" => stay.id, "over" => start_with("Séjour ##{stay.id}"), "step" => 2,
                                               "when" => start_with("Samedi 14 → dimanche 15 février"))
      expect(inertia.props[:thread]["commentableId"]).to eq(stay.id)
    end

    # Le contact porté par la réservation d'origine a quitté la modale (Michael
    # 2026-07-28) : il doublonnait le bloc Client juste en dessous. Il reste
    # visible dans le formulaire d'édition (cf. stays_origin_contact_spec).
    it "n'affiche plus le bloc Contact de la réservation d'origine" do
      expect(sheet_of(stay)["contact"].to_json).not_to include("Jean Dupont")
    end

    it "shows the OTA platform badge for an Airbnb booking" do
      airbnb_stay = Stay.create!(customer: customer, arrival_date: Date.new(2026, 3, 1), departure_date: Date.new(2026, 3, 2), status: "confirmed")
      airbnb_booking = Booking.create!(firstname: "Guest", from_date: Date.new(2026, 3, 1), to_date: Date.new(2026, 3, 2), adults: 2, status: "confirmed", platform: "airbnb")
      airbnb_stay.stay_items.create!(bookable: airbnb_booking)

      expect(sheet_of(airbnb_stay)["platform"]).to eq("airbnb")
    end

    it "shows no platform badge for a direct booking" do
      expect(sheet_of(stay)["platform"]).to be_nil # booking ci-dessus = plateforme par défaut (nil/direct)
    end

    # Adresse du client sous son nom (Michael 2026-08-29) : on répond au client
    # depuis la modale, sans détour par la fiche client.
    it "affiche l'adresse du client en lien mailto sous son nom" do
      expect(sheet_of(stay)["contact"]["email"]).to eq("stayshow@example.com")
    end

    it "ne propose jamais l'adresse du fourre-tout en mailto" do
      catch_all = Customer.create!(email: Customer::CATCH_ALL_EMAIL, customer_type: "individual")
      orphan = Stay.create!(customer: catch_all, arrival_date: Date.new(2026, 4, 1),
                            departure_date: Date.new(2026, 4, 2), status: "confirmed")

      expect(sheet_of(orphan)["contact"]["email"]).to be_nil
    end

    # Sur un fourre-tout, la seule adresse qui joint vraiment quelqu'un est celle
    # portée par la réservation d'origine.
    it "affiche l'adresse de la réservation d'origine sur un séjour fourre-tout" do
      catch_all = Customer.create!(email: Customer::OTA_CATCH_ALL_EMAILS["airbnb"], customer_type: "individual")
      legacy = Stay.create!(customer: catch_all, arrival_date: Date.new(2026, 5, 1),
                            departure_date: Date.new(2026, 5, 2), status: "confirmed")
      legacy.stay_items.create!(bookable: Booking.create!(firstname: "Freya", email: "freya@example.com",
                                                          from_date: Date.new(2026, 5, 1), to_date: Date.new(2026, 5, 2),
                                                          adults: 2, status: "confirmed", platform: "airbnb"))

      expect(sheet_of(legacy)["contact"]["email"]).to eq("freya@example.com")
    end

    it "includes a reassign form prefilled from the booking (name + group, email blank)" do
      expect(sheet_of(stay)["billing"]["reassign"]).to include("firstName" => "Jean", "lastName" => "Dupont", "group" => "Les Amis",
                                                               "searchUrl" => search_customers_path)
    end
  end
end
