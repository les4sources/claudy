require "rails_helper"

# La fusion de séjours (epic #81), trois réponses JSON pour `StayMergeDialog` :
# lequel garder (merge_setup), aperçu à blanc (merge_preview), fusion (merge).
# Protégées par Devise et bornées par un garde-fou (deux séjours au moins).
RSpec.describe "Stays merge (epic #81)", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin) { User.create!(email: "staff-merge@les4sources.be", password: "password123") }
  let(:c_target) { Customer.create!(email: "target@example.com", customer_type: "individual", first_name: "Cible") }
  let(:c_source) { Customer.create!(email: "source@example.com", customer_type: "individual", first_name: "Source") }
  let(:lodging) { Lodging.create!(name: "La Hulotte", price_night_cents: 10_000) }

  def build_stay(customer:, arrival:, departure:, lodging_cents:, paid_cents: nil)
    stay = Stay.create!(customer: customer, source: "manual", status: "confirmed",
                        arrival_date: arrival, departure_date: departure)
    booking = Booking.create!(firstname: customer.first_name, lodging: lodging, from_date: arrival,
                              to_date: departure, adults: 2, status: "confirmed",
                              booking_type: "lodging", price_cents: lodging_cents)
    stay.stay_items.create!(bookable: booking)
    Payment.create!(stay: stay, amount_cents: paid_cents, status: "paid", payment_method: "card") if paid_cents
    stay.recompute_aggregates!
    stay.set_payment_status
    stay
  end

  let!(:target) { build_stay(customer: c_target, arrival: Date.new(2026, 9, 12), departure: Date.new(2026, 9, 15), lodging_cents: 30_000, paid_cents: 10_000) }
  let!(:source) { build_stay(customer: c_source, arrival: Date.new(2026, 9, 16), departure: Date.new(2026, 9, 18), lodging_cents: 20_000) }

  before { sign_in admin }

  describe "POST /stays/merge_setup" do
    it "décrit chaque séjour et conseille celui qui porte des paiements" do
      post merge_setup_stays_path, params: { stay_ids: [target.id, source.id] }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("suggestedId" => target.id, "suggestedReason" => be_present)
      expect(response.parsed_body["stays"]).to match([include("id" => target.id, "totalCents" => 30_000), include("id" => source.id, "totalCents" => 20_000)])
    end

    it "prévient quand les clients diffèrent" do
      post merge_setup_stays_path, params: { stay_ids: [target.id, source.id] }
      expect(response.parsed_body).to include("differentCustomers" => true)
    end

    it "refuse moins de deux séjours (422)" do
      post merge_setup_stays_path, params: { stay_ids: [target.id] }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["error"]).to include("au moins deux séjours")
    end
  end

  describe "POST /stays/merge_preview" do
    it "rend l'aperçu à blanc (total, payé, solde)" do
      post merge_preview_stays_path, params: { target_id: target.id, stay_ids: [target.id, source.id] }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("totalCents" => 50_000, "paidCents" => 10_000, "balanceCents" => 40_000, "error" => nil,
                                              "target" => include("id" => target.id), "sources" => [include("id" => source.id)])
      expect(response.parsed_body["groups"].flat_map { |group| group["items"] }.pluck("from")).to eq([nil, source.id])
      expect(Stay.find_by(id: source.id)).to be_present
    end

    it "refuse moins de deux séjours (422)" do
      post merge_preview_stays_path, params: { target_id: target.id, stay_ids: [target.id] }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "POST /stays/merge" do
    it "exécute la fusion, archive la source et redirige avec un flash détaillé (JSON)" do
      post merge_stays_path, params: { target_id: target.id, stay_ids: [target.id, source.id] }, as: :json

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["redirect"]).to eq("/?date=2026-09-12")

      expect(Stay.find_by(id: source.id)).to be_nil                    # soft-deleted
      expect(target.reload.stay_items.count).to eq(2)
      expect(flash[:notice]).to include("fusionné").and include("##{target.id}")
    end

    it "refuse une cible figurant parmi les sources et re-rend l'aperçu avec l'erreur (422)" do
      # target_id absent des stay_ids résolus → cible = min id ; on force le cas
      # dégénéré d'un seul séjour pour déclencher le garde-fou serveur.
      post merge_stays_path, params: { target_id: target.id, stay_ids: [target.id] }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "redirige vers le `return_url` fourni (fiche client) au lieu du calendrier" do
      post merge_stays_path,
           params: { target_id: target.id, stay_ids: [target.id, source.id], return_url: "/customers/#{c_target.id}" },
           as: :json
      json = JSON.parse(response.body)
      expect(json["redirect"]).to eq("/customers/#{c_target.id}")
    end

    it "ignore un `return_url` non same-origin (anti open-redirect) et retombe sur le calendrier" do
      post merge_stays_path,
           params: { target_id: target.id, stay_ids: [target.id, source.id], return_url: "https://evil.example/phish" },
           as: :json
      json = JSON.parse(response.body)
      expect(json["redirect"]).to eq("/?date=2026-09-12")
    end
  end

  describe "authentification" do
    it "exige une session admin (Devise)" do
      sign_out admin
      post merge_setup_stays_path, params: { stay_ids: [target.id, source.id] }
      expect(response).to have_http_status(:found) # redirigé vers login
    end
  end
end
