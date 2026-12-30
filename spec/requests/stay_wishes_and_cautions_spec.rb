require "rails_helper"
require Rails.root.join("spec/support/stay_sheet_helpers")

# Fiche séjour : souhaits d'activités à placer et cautions (Michael, 2026-12-22).
RSpec.describe "Fiche séjour — souhaits et cautions", type: :request do
  include StaySheetHelpers
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  let(:user) { User.create!(email: "agent-souhaits@les4sources.be", password: "password123") }
  let(:customer) { Customer.create!(email: "equipe@example.com", customer_type: "individual", first_name: "Camille", last_name: "Martin") }
  let(:arrival) { Date.current + 30 }
  let(:status) { "pending" }
  let(:stay) do
    Stay.create!(customer: customer, status: status, arrival_date: arrival, departure_date: arrival + 1)
  end
  let(:porteur) { Human.create!(name: "Béné Test", email: "bene-test@example.com") }
  let!(:disc_golf) do
    Experience.create!(name: "Découverte du disc-golf", human: porteur, duration_hours: 2, price_cents: 1_000, minimum_price_cents: 5_000)
  end
  let(:wish) { stay.activity_wishes.create!(experience: disc_golf, participants: 4, wished_on: arrival, starts_at: "14h") }

  before { sign_in user }

  around do |example|
    previous = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
    ActiveJob::Base.queue_adapter = previous
  end

  def place(wish, **attrs)
    post place_stay_activity_wish_path(stay, wish),
         params: { stay_activity_wish: { wished_on: arrival.iso8601, starts_at: "14h", participants: 4 }.merge(attrs) }, as: :json
  end

  describe "souhaits" do
    it "note un souhait sans rien réserver ni compter" do
      post stay_activity_wishes_path(stay),
           params: { stay_activity_wish: { experience_id: disc_golf.id, participants: 4, wished_on: arrival.iso8601, starts_at: "14h", notes: "plutôt débutants" } }

      expect(stay.experience_bookings).to be_empty
      expect(stay.reload.total_amount_cents).to eq(0)

      expect(sheet_of(stay)["activities"]["wishes"].sole).to include("notes" => "plutôt débutants", "carriers" => "Béné Test")
    end

    it "le place d'un clic : créneau créé pour ce groupe, réservation confirmée, total à jour" do
      expect { place(wish) }.not_to have_enqueued_mail(ActivitySelectionMailer)

      expect(response).to have_http_status(:ok)
      booking = stay.experience_bookings.sole
      expect(booking).to have_attributes(status: "confirmed", participants: 4)
      expect(booking.experience_availability).to have_attributes(available_on: arrival, starts_at: "14:00", max_participants: 4)
      expect(booking.experience_availability).to be_full
      # 4 × 10 € = 40 €, sous le minimum de 50 €.
      expect(stay.reload.total_amount_cents).to eq(5_000)
      expect(sheet["activities"]["wishes"]).to be_empty
      expect(sheet["money"]["total"]).to include("50")
    end

    it "reprend le créneau existant de la même heure" do
      slot = disc_golf.experience_availabilities.create!(available_on: arrival, starts_at: "14:00", max_participants: 16)
      place(wish)

      expect(stay.experience_bookings.sole.experience_availability).to eq(slot)
    end

    # Michael, 2026-12-30 : l'heure est convenue avec le porteur, ses créneaux
    # ouverts n'ont plus leur mot à dire.
    it "se place même s'il chevauche un créneau ouvert" do
      opened = disc_golf.experience_availabilities.create!(available_on: arrival, starts_at: "13:00")
      place(wish)

      expect(stay.experience_bookings.sole.experience_availability).to have_attributes(starts_at: "14:00", for_group: true)
      expect(opened.reload).not_to be_for_group
    end

    it "demande une heure lisible" do
      place(wish, starts_at: "matin")

      expect(sheet_alert).to include("Indique l'heure de début")
    end

    it "redevient à placer quand la réservation est retirée" do
      place(wish)
      stay.experience_bookings.sole.update!(status: "cancelled")

      expect(stay.activity_wishes.to_place).to eq([wish])
      place(wish)
      expect(stay.experience_bookings.active.count).to eq(1)
    end

    it "se retire" do
      delete stay_activity_wish_path(stay, wish)

      expect(stay.activity_wishes.reload).to be_empty
    end

    context "séjour déjà confirmé" do
      let(:status) { "confirmed" }

      it "prévient le client" do
        wish
        expect { place(wish) }.to have_enqueued_mail(ActivitySelectionMailer, :booking_added_by_team)
        expect(sheet_notice).to include("Le client est prévenu.")
      end
    end
  end

  describe "cautions" do
    it "se reçoit, se rend, et reste hors du total" do
      post stay_cautions_path(stay), params: { stay_caution: { label: "Matériel de disc-golf", amount: "50" } }
      caution = stay.cautions.sole
      expect(caution.amount_cents).to eq(5_000)

      patch stay_caution_path(stay, caution, step: "cash"), as: :json
      expect(sheet["cautions"]["items"].sole["status"]["label"]).to include("Reçue en espèces")
      expect(caution.reload).to be_held

      patch stay_caution_path(stay, caution, step: "returned")
      expect(caution.reload).to be_returned

      patch stay_caution_path(stay, caution, step: "back")
      expect(caution.reload).to be_held
      expect(stay.reload).to have_attributes(total_amount_cents: 0, amount_paid_cents: 0)
    end

    it "refuse une caution sans montant" do
      post stay_cautions_path(stay), params: { stay_caution: { label: "Clés", amount: "" } }

      expect(stay.cautions).to be_empty
      expect(flash[:alert]).to include("montant")
    end

    it "ne se rend pas avant d'être reçue" do
      caution = stay.cautions.create!(label: "Clés", amount_cents: 5_000)
      patch stay_caution_path(stay, caution, step: "returned")

      expect(caution.reload).not_to be_returned
    end
  end

  describe "alertes" do
    it "rappelle la mise au vert dont le délai s'achève, et la caution à rendre" do
      retreat = Stay.create!(customer: customer, status: "pending", category: "retreat", source: "reservation",
                             arrival_date: arrival, departure_date: arrival + 1, created_at: 10.days.ago)
      past = Stay.create!(customer: customer, status: "confirmed", arrival_date: Date.current - 3, departure_date: Date.current - 2)
      past.cautions.create!(label: "Matériel de disc-golf", amount_cents: 5_000, received_at: 3.days.ago, received_method: "cash")

      get "/aujourdhui"
      todos = inertia.props[:todos]
      expect(todos.map { |todo| todo["title"] }).to include("1 mise au vert à confirmer", "1 caution à rendre")
      expect(todos.first["detail"]).to include("délai dépassé")
      expect(todos.first["href"]).to include("open_stay=#{retreat.id}")

      expect(sheet_of(retreat)["deadline"]["label"]).to include("délai dépassé")
    end
  end

  it "suit le séjour dans une fusion" do
    wish
    stay.cautions.create!(label: "Clés", amount_cents: 5_000)
    target = Stay.create!(customer: customer, status: "pending", arrival_date: arrival, departure_date: arrival + 1)
    service = Stays::MergeService.new(target: target, sources: [stay])

    expect(service.run).to be_truthy
    expect(target.activity_wishes.count).to eq(1)
    expect(target.cautions.count).to eq(1)
  end
end
