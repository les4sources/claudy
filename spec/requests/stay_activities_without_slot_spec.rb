require "rails_helper"
require Rails.root.join("spec/support/stay_form_helpers")

# Michael, 2026-12-30 : l'accueil a déjà vu avec le porteur si c'est possible.
# Une activité s'ajoute donc à un séjour sans qu'un créneau ait été ouvert, à
# confirmer ou déjà confirmée, depuis la fiche et depuis le formulaire.
RSpec.describe "Activités d'un séjour, sans créneau", type: :request, inertia: true, queue_adapter: :test do
  include Devise::Test::IntegrationHelpers
  include StayFormHelpers

  let(:user)     { User.create!(email: "accueil@les4sources.be", password: "password123") }
  let(:customer) { Customer.create!(email: "groupe@example.com", first_name: "Alice", last_name: "Martin") }
  let(:anna)     { Human.create!(name: "Anna", email: "anna@example.com", status: "active") }
  let(:donkeys)  { Experience.create!(name: "Balade avec les ânes", duration_hours: 2, price_cents: 1_000, max_participants: 8, human: anna) }
  let(:arrival)  { Date.current + 20 }
  let(:status)   { "confirmed" }
  let(:stay)     { Stay.create!(customer: customer, source: "manual", status: status, arrival_date: arrival, departure_date: arrival + 2) }
  let(:booking)  { stay.experience_bookings.sole }

  before { sign_in user }

  def told = have_enqueued_mail(ActivitySelectionMailer, :booking_added_by_team)

  describe "depuis la fiche" do
    def add(**attributes)
      post stay_experience_bookings_path(stay), as: :json, params: {
        experience_booking: { experience_id: donkeys.id, available_on: (arrival + 1).iso8601, starts_at: "10h30", participants: 12, status: "pending" }.merge(attributes)
      }
    end
    def activities = response.parsed_body["sheet"]["activities"]

    it "propose tout le catalogue, sans un mot sur les créneaux" do
      donkeys
      get stay_path(stay), as: :json
      expect(activities["catalogue"].pluck("label")).to eq(["Balade avec les ânes"])
      expect(activities).to include("defaultDate" => arrival.iso8601, "tellsCustomer" => true)
    end

    it "note l'activité à confirmer, puis la confirme en prévenant le client" do
      expect { add }.not_to told
      expect(response).to have_http_status(:ok)
      expect(booking).to be_pending
      expect(booking.experience_availability).to have_attributes(available_on: arrival + 1, starts_at: "10:30", duration_minutes: 120, for_group: true)
      expect(activities["bookings"].sole["status"]["label"]).to eq("À confirmer")
      expect(stay.reload.total_amount_cents).to eq(12_000)

      expect { patch confirm_experience_booking_path(booking, from: "stay"), as: :json }.to have_enqueued_mail(ActivitySelectionMailer, :booking_confirmed)
      expect(booking.reload).to have_attributes(status: "confirmed", carrier_fee_cents: be_positive)
    end

    it "la pose directement confirmée, et prévient le client" do
      expect { add(status: "confirmed") }.to told
      expect(booking).to be_confirmed
      expect(response.parsed_body["notice"]).to include("le client est prévenu")
    end

    it "la laisse chevaucher un créneau du porteur, et n'en crée pas un second à la même heure" do
      opened = donkeys.experience_availabilities.create!(available_on: arrival + 1, starts_at: "10:00")
      add
      expect(booking.experience_availability).not_to eq(opened)

      add(starts_at: "10:00")
      expect(stay.experience_bookings.order(:id).last.experience_availability).to eq(opened)
    end

    it "dit ce qui manque, et n'enregistre rien" do
      add(starts_at: "")
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["alert"]).to eq("Indique l'heure de début (10h, 10h30).")
      add(participants: 0)
      expect(response.parsed_body["alert"]).to eq("Indique le nombre de participants.")
      add(starts_at: "23h")
      expect(response.parsed_body["alert"]).to eq("Balade avec les ânes : doit tenir entre 8h et 22h.")
      expect([stay.experience_bookings.count, ExperienceAvailability.count]).to eq([0, 0])
    end

    it "retient qui l'anime quand elle est portée à plusieurs" do
      colin = Human.create!(name: "Colin", email: "colin@example.com", status: "active")
      donkeys.update!(carrier_human_ids: [anna.id, colin.id])
      add(performed_by_id: colin.id)
      expect(booking.performed_by).to eq(colin)
    end

    it "change de jour et d'heure tant qu'elle n'a pas eu lieu" do
      add(status: "confirmed")
      left = booking.experience_availability
      patch experience_booking_path(booking), as: :json, params: { experience_booking: { participants: 12, available_on: arrival.iso8601, starts_at: "14h" } }

      expect(response.parsed_body["notice"]).to include("à 14h", "pas prévenu du changement")
      expect(booking.reload.experience_availability).to have_attributes(available_on: arrival, starts_at: "14:00")
      expect(ExperienceAvailability.exists?(left.id)).to be(false)

      booking.update!(outcome: "held")
      patch experience_booking_path(booking), as: :json, params: { experience_booking: { participants: 5, available_on: arrival.iso8601, starts_at: "16h" } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(booking.reload).to have_attributes(participants: 12)
    end

    context "quand le séjour n'est pas encore confirmé" do
      let(:status) { "pending" }

      it "n'écrit pas au client, ni à l'ajout ni à la confirmation" do
        expect { add(status: "confirmed") }.not_to told
        expect(response.parsed_body["notice"]).to include("le client n'est pas prévenu")

        add(starts_at: "14h")
        waiting = stay.experience_bookings.pending.sole
        expect { patch confirm_experience_booking_path(waiting, from: "stay"), as: :json }.not_to have_enqueued_mail(ActivitySelectionMailer, :booking_confirmed)
        expect(waiting.reload).to be_confirmed
      end
    end
  end

  describe "depuis le formulaire" do
    let(:row) { { experience_id: donkeys.id, date: (arrival + 1).iso8601, starts_at: "10h", participants: 12, status: "pending" } }

    def form_params(*rows, **attributes)
      { stay: { customer_mode: "existing", customer_id: customer.id, arrival_date: arrival.iso8601, departure_date: (arrival + 2).iso8601,
                status: status, source: "manual", experiences: rows }.merge(attributes) }
    end

    it "crée le séjour avec une activité confirmée et une autre à confirmer" do
      post stays_path, params: form_params(row, row.merge(starts_at: "14h", status: "confirmed")), as: :json
      created = Stay.last
      expect(created.experience_bookings.order(:id).map { |b| [b.experience_availability.starts_at, b.status, b.participants] })
        .to eq([["10:00", "pending", 12], ["14:00", "confirmed", 12]])
      expect(created.total_amount_cents).to eq(24_000)
    end

    it "refuse une heure illisible sans rien créer" do
      expect { post stays_path, params: form_params(row.merge(starts_at: "matin")), as: :json }.not_to change(Stay, :count)
      expect_refusal("Indique l'heure de début")
    end

    it "relit l'activité enregistrée, puis la confirme et prévient le client" do
      expect { patch stay_path(stay), params: form_params(row), as: :json }.not_to told
      saved = form_of(stay)[:initial]["activities"].sole
      expect(saved).to include("name" => "Balade avec les ânes", "date" => (arrival + 1).iso8601, "startsAt" => "10h",
                               "participants" => "12", "status" => "pending", "settled" => false)

      kept = { availability_id: saved["availabilityId"], participants: 14, status: "confirmed" }
      expect { patch stay_path(stay), params: form_params(kept), as: :json }.to told
      expect(booking).to have_attributes(status: "confirmed", participants: 14)

      expect { patch stay_path(stay), params: form_params(kept.merge(status: "pending")), as: :json }.not_to told
      expect(booking.reload).to be_confirmed
      expect(form_of(stay)[:initial]["activities"].sole).to include("settled" => true)
    end

    it "garde les deux quand la même activité est notée deux fois à la même heure" do
      patch stay_path(stay), params: form_params(row, row.merge(participants: 5)), as: :json
      saved = form_of(stay)[:initial]["activities"].map { |line| { availability_id: line["availabilityId"], participants: line["participants"], status: "pending" } }
      patch stay_path(stay), params: form_params(*saved), as: :json
      expect(stay.experience_bookings.active.order(:id).pluck(:participants)).to eq([12, 5])
      patch stay_path(stay), params: form_params(saved.first), as: :json
      expect(stay.experience_bookings.active.pluck(:participants)).to eq([12])
    end
  end

  it "ne propose jamais le créneau d'un groupe à un autre, même libéré" do
    slot = Activities::GroupSlot.find_or_create!(experience: donkeys, date: arrival + 1, starts_at: "10h", participants: 12)
    donkeys.update!(published_at: Time.current)
    stay.update!(activity_selection_token: "jeton-test") if stay.activity_selection_token.blank?

    get public_activity_selection_path(stay.activity_selection_token)
    expect(response.body).not_to include("Balade avec les ânes")

    stay.experience_bookings.create!(experience_availability: slot, participants: 12)
    get public_activity_selection_path(stay.activity_selection_token)
    expect(response.body).to include("Balade avec les ânes")
  end
end
