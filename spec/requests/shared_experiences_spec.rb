require "rails_helper"
require Rails.root.join("spec/support/stay_sheet_helpers")

# Les écrans d'une activité portée à plusieurs (Michael, 2026-12-22).
RSpec.describe "Activité portée à plusieurs", type: :request do
  include StaySheetHelpers
  include Devise::Test::IntegrationHelpers

  let(:bene) { Human.create!(name: "Béné", email: "bene@example.com", status: "active") }
  let(:colin) { Human.create!(name: "Colin", email: "colin@example.com", status: "active") }
  let(:outsider) { Human.create!(name: "Seb", email: "seb@example.com", status: "active") }
  let!(:shared) { Experience.create!(name: "Disc-golf", duration_hours: 2, price_cents: 1000, min_participants: 1, carrier_human_ids: [bene.id, colin.id]) }
  let(:customer) { Customer.create!(first_name: "Léa", last_name: "Durand", email: "lea@example.com") }
  let(:stay) { Stay.create!(customer: customer, status: "confirmed", arrival_date: Date.current - 3, departure_date: Date.current + 9) }
  let(:team) { User.create!(email: "equipe@example.com", password: "password123") }

  def booking(on: Date.current - 2, status: "confirmed")
    slot = ExperienceAvailability.create!(experience: shared, available_on: on, starts_at: "10:00")
    stay.experience_bookings.create!(experience_availability: slot, participants: 4, status: status)
  end

  context "côté équipe" do
    before { sign_in team }

    it "enregistre plusieurs porteurs depuis le formulaire" do
      patch experience_path(shared), params: { experience: { carrier_human_ids: ["", colin.id, outsider.id] } }
      expect(shared.reload.carrier_people).to eq([colin, outsider])
      get experience_path(shared)
      expect(response.body).to include("Colin", "Seb")
      get experiences_path
      expect(response.body).to include("Colin et Seb")
    end

    it "demande qui l'a animée dans « À confirmer »" do
      resa = booking
      get outcomes_experience_bookings_path
      expect(inertia.props[:bookings].sole["carriers"].pluck("name")).to eq(%w[Béné Colin])

      patch record_outcome_experience_booking_path(resa, outcome: "held")
      expect(flash[:alert]).to include("Béné et Colin")
      patch record_outcome_experience_booking_path(resa, outcome: "held"), params: { performed_by_id: outsider.id }
      expect(resa.reload.outcome).to be_nil
      patch record_outcome_experience_booking_path(resa, outcome: "held"), params: { performed_by_id: colin.id }
      expect(resa.reload).to have_attributes(outcome: "held", performed_by: colin)
    end

    it "valide un créneau passé sans le déclarer tenu tant que personne n'est désigné" do
      resa = booking(status: "pending")
      patch confirm_experience_booking_path(resa)
      expect(resa.reload).to have_attributes(status: "confirmed", outcome: nil)
      expect(flash[:notice]).to include("À confirmer")
    end

    it "désigne la personne depuis la fiche séjour" do
      resa = booking(on: Date.current + 4)
      patch experience_booking_path(resa), params: { experience_booking: { participants: 4, performed_by_id: bene.id } }, as: :json
      expect(resa.reload.performed_by).to eq(bene)
      expect(sheet_notice).to include("animée par Béné")
      get experience_booking_path(resa)
      expect(response.body).to include("Béné et Colin")
    end

    it "place un souhait au nom de qui a dit oui" do
      wish = stay.activity_wishes.create!(experience: shared, participants: 4, wished_on: Date.current + 4, starts_at: "14:00")
      post place_stay_activity_wish_path(stay, wish), params: {
        performed_by_id: colin.id, stay_activity_wish: { wished_on: wish.wished_on.iso8601, starts_at: "14h", participants: 4 }
      }
      expect(wish.reload.experience_booking.performed_by).to eq(colin)
    end
  end

  it "ouvre l'activité à chacun de ses porteurs restreints, pas aux autres" do
    sign_in User.create!(email: colin.email, password: "password123", human: colin, restricted_to_experiences: true)
    get experience_path(shared)
    expect(response).to have_http_status(:ok)
    expect(ExperienceAvailability.for_user(colin.user)).to be_empty.or all(have_attributes(experience: shared))

    sign_in User.create!(email: outsider.email, password: "password123", human: outsider, restricted_to_experiences: true)
    get experience_path(shared)
    expect(response).to redirect_to(experiences_path)
  end

  context "depuis les liens des emails" do
    it "fait dire qui l'animera à la validation" do
      resa = booking(on: Date.current + 4, status: "pending")
      get activity_validation_path(resa.validation_token)
      expect(response.body).to include("Béné", "Colin")
      post activity_validation_confirm_path(resa.validation_token), params: { performed_by_id: bene.id }
      expect(resa.reload).to have_attributes(status: "confirmed", performed_by: bene)
    end

    it "exige qui l'a animée, parmi les porteurs seulement" do
      resa = booking
      get activity_outcome_path(resa.outcome_token)
      expect(response.body).to include("Qui l&#39;a animée ?")
      post activity_outcome_held_path(resa.outcome_token), params: { performed_by_id: outsider.id }
      expect(response).to have_http_status(:unprocessable_entity)
      post activity_outcome_held_path(resa.outcome_token), params: { performed_by_id: colin.id }
      expect(resa.reload).to have_attributes(outcome: "held", performed_by: colin)
      expect(response.body).to include("le relevé de rémunération de Colin")
    end
  end
end
