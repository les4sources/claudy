require "rails_helper"

# Phase 1 de l'epic #25 — renommage UI « Expérience » → « Activité »
# (le modèle et les routes restent `Experience*` ; seuls les libellés changent)
RSpec.describe "Experiences (UI « Activités »)", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent@les4sources.be", password: "password123") }
  before { sign_in user }

  describe "GET /experiences" do
    # 2026-07-20 : le libellé du MENU paramètres est redevenu « Expériences »
    # (décision Michael) — l'interdiction globale du mot est levée ; les pages
    # elles-mêmes continuent de parler d'« activités ».
    it "liste les activités et propose d'en ajouter une" do
      Experience.create!(name: "Balade", price_cents: 750, fixed_price_cents: 0, min_participants: 2)
      get experiences_path

      expect_inertia.to render_component("experiences/index")
      expect(inertia.props[:newUrl]).to eq(new_experience_path)
      expect(inertia.props[:experiences].sole).to include("name" => "Balade", "priceCents" => 750, "upcomingSlots" => 0,
                                                          "participants" => "À partir de 2 participants")
    end
  end

  describe "GET /experiences/new" do
    it "ouvre un formulaire vide" do
      get new_experience_path

      expect_inertia.to render_component("experiences/new")
      expect(inertia.props[:experience]).to include("id" => nil, "name" => "", "carrierHumanIds" => [])
      expect(inertia.props[:urls]).to include("submit" => experiences_path)
    end
  end

  describe "un enregistrement refusé" do
    it "revient au formulaire avec un message par champ" do
      post experiences_path, params: { experience: { name: "", fixed_price: "0", price: "10", min_participants: "1" } }

      expect(response).to redirect_to(new_experience_path)
      follow_redirect!
      expect(inertia.props[:errors]).to include("name")
    end
  end
end
