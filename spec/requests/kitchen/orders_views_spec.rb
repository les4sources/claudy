require "rails_helper"
require Rails.root.join("spec/support/kitchen_board_helpers")

# Les deux vues de la page Cuisine (2026-10-19) : Cuisine pour Stéphanie,
# Accueil pour Malau. Elles remplacent sept onglets qui se recoupaient — le même
# repas était dans trois onglets à la fois. Chaque vue montre toutes les
# demandes à venir, une seule fois, rangées par statut.
RSpec.describe "Cuisine — vues Cuisine et Accueil", type: :request do
  include KitchenBoardHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-vues@les4sources.be", password: "password123") }
  let!(:steph) { Human.create!(name: "Stéphanie", email: "steph-vues@les4sources.be", status: "active") }
  let!(:malau) { Human.create!(name: "Malau", email: "malau-vues@les4sources.be", status: "active") }
  let(:customer) { Customer.create!(email: "client-vues@example.com", first_name: "Groupe", last_name: "Scout") }
  let(:stay) { Stay.create!(customer: customer, source: "manual", status: "confirmed") }

  before { sign_in user }

  def order(**attrs)
    stay.meal_orders.create!({ kind: "repas", people: 10, date: Date.current + 10, responsible_human: steph }.merge(attrs))
  end

  let!(:a_valider) { order(validation: "pending") }
  let!(:info)      { order(status: "inquiry", validation: "accepted", date: Date.current + 11) }
  let!(:prevu)     { order(status: "requested", validation: "accepted", date: Date.current + 12) }
  let!(:a_couvrir) { order(validation: "refused", refusal_reason: "En congé", date: Date.current + 13) }

  describe "l'ordre des sections" do
    it "commence par ce que la cuisine doit faire dans la vue Cuisine" do
      open_board(view: :kitchen)
      expect(board["sections"].pluck("status")).to eq(%w[to_validate planned inquiry to_cover])
    end

    it "commence par ce que l'accueil doit faire dans la vue Accueil" do
      get kitchen_orders_path(view: :reception)
      expect(board["sections"].pluck("status")).to eq(%w[to_cover inquiry to_validate planned])
    end
  end

  describe "les gestes" do
    it "propose « Demande ferme » sur une demande d'info et « Confirmer » sur une demande ferme, côté Accueil" do
      get kitchen_orders_path(view: :reception)
      expect(board_order(info)["gestures"]).to eq(%w[firm cancel])
      expect(board_order(prevu)["gestures"]).to eq(%w[confirm])
    end
  end

  describe "« Prévu » dans la vue Cuisine" do
    it "reste une liste par date dans la vue Accueil" do
      get kitchen_orders_path(view: :reception)
      expect(board_section("planned")["groups"].sole["title"]).to be_nil
    end
  end

  describe "le sélecteur" do
    it "retient la dernière vue ouverte" do
      get kitchen_orders_path(view: :reception)
      get kitchen_orders_path
      expect(current_view).to eq("Accueil")
    end

    it "ouvre la vue Cuisine par défaut, et pour un ancien onglet" do
      get kitchen_orders_path(view: :upcoming)
      expect(response).to have_http_status(:ok)
      expect(current_view).to eq("Cuisine")
    end
  end

  describe "« À couvrir » → « Confier à… »" do
    it "rouvre la demande pour la nouvelle personne et la prévient" do
      ActionMailer::Base.deliveries.clear
      patch assign_kitchen_order_path(a_couvrir), params: { human_id: malau.id }

      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq([malau.email])
      expect(mail.subject).to include("Repas")

      a_couvrir.reload
      expect(a_couvrir.responsible_human).to eq(malau)
      expect(a_couvrir.validation).to eq("pending")
      expect(a_couvrir.refusal_reason).to be_nil
      expect(a_couvrir.board_status).to eq("to_validate")
    end
  end
end
