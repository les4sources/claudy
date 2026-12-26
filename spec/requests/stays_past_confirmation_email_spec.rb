require "rails_helper"
require Rails.root.join("spec/support/stay_sheet_helpers")

# Confirmer un séjour DÉJÀ PASSÉ (Michael, 2026-10-13) : c'est une
# régularisation. Le bouton ouvre une modale qui demande s'il faut écrire au
# client ; le choix voyage dans `notify_customer`. Un séjour à venir garde son
# bouton habituel (et son email automatique).
RSpec.describe "Stays — confirmer un séjour passé", type: :request do
  include StaySheetHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "admin-past-confirm@les4sources.be", password: "password123") }
  before { sign_in user }

  let!(:hulotte) do
    lodging = Lodging.create!(name: "La Hulotte", price_night_cents: 48_500)
    lodging.rooms << Room.create!(name: "Chambre 1", level: 1)
    lodging
  end

  def create_pending_stay(arrival:, departure:)
    draft = Reservations::Draft.new(
      lodging_id: hulotte.id, arrival_date: arrival, departure_date: departure,
      adults: 2, dogs_count: 0, first_name: "Alice", last_name: "Martin",
      email: "alice@example.com", phone: "0470111222"
    )
    Reservations::Builder.new(draft: draft, admin: true, source: "manual", status: "pending").tap(&:run!).stay
  end

  let(:past_stay) { create_pending_stay(arrival: Date.current - 10, departure: Date.current - 8) }

  before { ActionMailer::Base.deliveries.clear }

  it "affiche la modale de choix sur un séjour passé, pas sur un séjour à venir" do
    expect(sheet_of(past_stay)["actions"]["past"]).to include("email" => past_stay.customer.email, "sent" => nil)

    future = create_pending_stay(arrival: Date.current + 30, departure: Date.current + 32)
    expect(sheet_of(future)["actions"]["past"]).to be_nil
  end

  it "confirme sans email quand on le choisit" do
    patch update_status_stay_path(past_stay), params: { status: "confirmed", notify_customer: "0" }, as: :json

    expect(past_stay.reload.status).to eq("confirmed")
    expect(ActionMailer::Base.deliveries).to be_empty
    expect(past_stay.confirmation_email_sent_at).to be_nil
  end

  it "confirme et envoie l'email quand on le choisit, malgré la date passée" do
    patch update_status_stay_path(past_stay), params: { status: "confirmed", notify_customer: "1" }, as: :json

    expect(past_stay.reload.status).to eq("confirmed")
    expect(ActionMailer::Base.deliveries.map { |m| m[:tag]&.value }).to eq(["stay_confirmed"])
    expect(ActionMailer::Base.deliveries.first.to).to eq(["alice@example.com"])
    expect(past_stay.confirmation_email_sent_at).to be_present
  end

  it "garde l'email automatique d'un séjour à venir quand rien n'est précisé" do
    future = create_pending_stay(arrival: Date.current + 30, departure: Date.current + 32)
    patch update_status_stay_path(future), params: { status: "confirmed" }, as: :json

    expect(ActionMailer::Base.deliveries.map { |m| m[:tag]&.value }).to eq(["stay_confirmed"])
  end
end
