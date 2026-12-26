require "rails_helper"

# Epic #25 — Phase 2 (comptes porteurs) : le formulaire d'activité ne propose
# comme porteur·euse que des personnes pouvant avoir un compte (= ayant un email).
RSpec.describe "Experiences — sélection du porteur", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent@les4sources.be", password: "password123") }
  before { sign_in user }

  describe "GET /experiences/new" do
    it "ne propose comme porteur que les personnes ayant un email" do
      with_email    = Human.create!(name: "Avec Email Porteur", email: "porteur@example.com")
      without_email = Human.create!(name: "Aucun Email Ici")

      get new_experience_path

      expect(response).to have_http_status(:ok)
      people = inertia.props[:people]
      expect(people.pluck("id")).to include(with_email.id)
      expect(people.pluck("id")).not_to include(without_email.id)
      expect(people.find { |person| person["id"] == with_email.id }).to include("account" => false)
    end

    it "sait qui dispose déjà d'un compte" do
      human = Human.create!(name: "Porteur Connecté", email: "connecte@example.com")
      User.create!(email: "connecte@example.com", password: "password123", human: human)

      get new_experience_path

      expect(inertia.props[:people]).to include(include("name" => "Porteur Connecté", "account" => true))
    end
  end
end
