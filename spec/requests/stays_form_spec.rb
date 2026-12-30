require "rails_helper"
require Rails.root.join("spec/support/stay_form_helpers")

# Le formulaire d'un séjour (`Stays::FormProps`) : ce qu'il propose, ce qu'il
# préremplit, et ce que Rails lui renvoie quand il refuse. La saisie elle-même
# reste à l'écran (Michael, 2026-12-14) : voir `StayForm.test.tsx`.
RSpec.describe "Stays — formulaire", type: :request, inertia: true do
  include Devise::Test::IntegrationHelpers
  include StayFormHelpers

  let(:user) { User.create!(email: "admin-formulaire@les4sources.be", password: "password123") }
  before { sign_in user }

  let!(:lodging)      { Lodging.create!(name: "La Hulotte", summary: "gîte") }
  let!(:petite_salle) { Space.create!(name: "Petite Salle", code: "SAU", capacity: 1) }
  let(:arrival)   { (Date.current + 30).next_occurring(:monday) }
  let(:departure) { arrival + 4 }

  def params(overrides = {})
    { stay: {
      customer_mode: "new",
      new_customer: { first_name: "Léa", last_name: "Durand", email: "lea@example.com", phone: "0470123456" },
      arrival_date: arrival.iso8601, departure_date: departure.iso8601, adults: 2, children: 0, dogs_count: 0,
      lodging_id: lodging.id, status: "pending"
    }.deep_merge(overrides) }
  end

  def create_stay(overrides = {})
    post stays_path, params: params(overrides)
    Stay.order(:created_at).last
  end

  describe "ce qu'il propose" do
    it "part d'un séjour vide, en attente, saisi par l'équipe" do
      expect(new_form[:initial]).to include("customer" => nil, "arrivalDate" => "", "departureDate" => "", "roomsMode" => false,
                                            "status" => "pending", "source" => "manual", "platform" => "web", "priceOverrideCents" => nil)
      expect(choices("lodgings")).to eq([lodging.id.to_s])
      expect(choices("statuses")).to eq(%w[pending confirmed])
      expect(choices("spaces")).to eq(%w[grande_salle petite_salle cuisine_pro])
      expect(form[:urls]).to include("submit" => stays_path, "customers" => search_customers_path)
    end

    it "donne le tarif de chaque salle, tel que réglé dans Paramètres" do
      hint = -> { new_form[:options]["spaces"].find { |space| space["value"] == "petite_salle" }["hint"] }
      expect(hint.call).to eq("140 €/j · 90 €/½ j ou soir · 525 € les 5 jours")

      Rate.create!(key: "hall.petite_salle.journee", amount_cents: 15_500, label: "Petite salle — journée")
      Pricing::Rates.reset!
      expect(hint.call).to start_with("155 €/j")
    ensure
      Pricing::Rates.reset!
    end
  end

  describe "ce qu'il préremplit" do
    it "reprend le client, avec de quoi le reconnaître" do
      expect(form_of(create_stay)[:initial]["customer"]).to include("name" => "Léa Durand", "email" => "lea@example.com", "phone" => a_string_including("470"))
    end

    it "reprend la composition nuit par nuit et jour par jour" do
      stay = create_stay(per_night_resources: { tente: %w[3 3 0 0] }, space_slots: { petite_salle: ["", "", "", "", "journee_et_soiree"] }, status: "confirmed")
      values = form_of(stay)[:initial]
      expect(values["lodgingNights"]).to eq([lodging.id.to_s] * 4)
      expect(values["nights"].first.first(2)).to eq(%w[3 3])
      expect(values["spaces"][1]).to eq(["", "", "", "", "journee_et_soiree"])
      expect(values["status"]).to eq("confirmed")
    end
  end

  describe "ce qu'il refuse" do
    it "une organisation sans nom, sans rien créer" do
      expect { post stays_path, params: params(new_customer: { customer_type: "organization", organization_name: "" }) }
        .to change(Stay, :count).by(0).and change(Customer, :count).by(0)
      expect_refusal("Indique le nom du groupe / de l'organisation", on: "organizationName")
    end

    it "la même à la modification, sans toucher au client" do
      stay = create_stay
      patch stay_path(stay), params: params(new_customer: { email: "autre@example.com", customer_type: "organization", organization_name: "" })
      expect_refusal("Indique le nom du groupe", on: "organizationName")
      expect(stay.reload.customer.email).to eq("lea@example.com")
    end

    # L'écran garde sa saisie : la réponse n'apporte que l'erreur.
    it "un gîte déjà pris, en revenant au formulaire" do
      Unavailability.create!(lodging: lodging, date: arrival)
      post stays_path, params: params, headers: { "Referer" => new_stay_url(date: arrival.iso8601) }
      expect(response).to redirect_to(new_stay_url(date: arrival.iso8601))
      expect_refusal("plus disponibles")
    end
  end

  describe "ce qu'il enregistre" do
    it "le canal, la plateforme et le statut choisis" do
      stay = create_stay(source: "ota", platform: "airbnb", status: "confirmed", price_override: "500")
      expect(stay).to have_attributes(source: "ota", status: "confirmed")
      expect(stay.stay_items.find_by(bookable_type: "Booking").bookable.platform).to eq("airbnb")
    end

    it "un séjour venu du site, choisi à l'écran" do
      stay = create_stay(source: "reservation", platform: "web")
      expect(stay).to have_attributes(source: "reservation", status: "pending")
      expect(form_of(stay)[:initial]).to include("source" => "reservation", "platform" => "web")
    end

    it "une organisation et son nom, ou un particulier" do
      expect(create_stay(new_customer: { customer_type: "organization", organization_name: "École de Godinne" }).customer)
        .to have_attributes(customer_type: "organization", organization_name: "École de Godinne")
      expect(create_stay(lodging_id: "", new_customer: { email: "alice@example.com", customer_type: "individual" }).customer.customer_type).to eq("individual")
    end
  end
end
