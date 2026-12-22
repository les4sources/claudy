require "rails_helper"

# Epic #55 — Phase 2 : canal ADMIN de validation/refus des activités, avec
# scoping d'autorisation par porteur.
RSpec.describe "ExperienceBookings — canal admin", type: :request, queue_adapter: :test do
  include Devise::Test::IntegrationHelpers

  let(:customer) { Customer.create!(email: "client@example.com", customer_type: "individual") }
  let(:stay)     { Stay.create!(customer: customer, arrival_date: Date.today + 20, departure_date: Date.today + 22) }

  # Porteuse A + son compte
  let(:porteur_a)  { Human.create!(name: "Porteuse A", email: "a@example.com") }
  let(:user_a)     { User.create!(email: "a@example.com", password: "password123", human: porteur_a, restricted_to_experiences: true) }
  let(:exp_a)      { Experience.create!(name: "Balade ânes", human: porteur_a) }
  let(:avail_a)    { ExperienceAvailability.create!(experience: exp_a, available_on: Date.today + 21, starts_at: "10:00") }
  let(:booking_a)  { ExperienceBooking.create!(experience_availability: avail_a, stay: stay, participants: 2) }

  # Porteur B + son compte (pour prouver le cloisonnement)
  let(:porteur_b)  { Human.create!(name: "Porteur B", email: "b@example.com") }
  let(:user_b)     { User.create!(email: "b@example.com", password: "password123", human: porteur_b, restricted_to_experiences: true) }
  let(:exp_b)      { Experience.create!(name: "Poterie", human: porteur_b) }
  let(:avail_b)    { ExperienceAvailability.create!(experience: exp_b, available_on: Date.today + 21, starts_at: "14:00") }
  let(:booking_b)  { ExperienceBooking.create!(experience_availability: avail_b, stay: stay, participants: 1) }

  describe "GET /experience_bookings (index)" do
    it "un porteur ne voit que ses propres activités" do
      booking_a; booking_b
      sign_in user_a
      get experience_bookings_path
      expect(response.body).to include("Balade ânes")
      expect(response.body).not_to include("Poterie")
    end

    it "un admin global voit toutes les activités" do
      booking_a; booking_b
      admin = User.create!(email: "staff@les4sources.be", password: "password123")
      sign_in admin
      get experience_bookings_path
      expect(response.body).to include("Balade ânes")
      expect(response.body).to include("Poterie")
    end

    # Michael 2026-11-12 : l'avatar de qui a tenu l'activité, la personne nommée
    # sur la réservation sinon le porteur.
    it "montre l'avatar de qui tient l'activité" do
      remplacante = Human.create!(name: "Magali Remplaçante", email: "m@example.com")
      booking_a
      booking_b.update!(performed_by: remplacante)
      admin = User.create!(email: "staff@les4sources.be", password: "password123")
      sign_in admin
      get experience_bookings_path
      expect(response.body).to include("Tenue par Porteuse A")
      expect(response.body).to include("Tenue par Magali Remplaçante")
      expect(response.body).not_to include("Tenue par Porteur B")
    end
  end

  # Michael 2026-12-22 : grouper par activité, distinguer l'à venir du passé.
  describe "GET /experience_bookings (nouvelle interface)" do
    let(:admin) { User.create!(email: "staff@les4sources.be", password: "password123", new_interface: true) }

    def book(experience, date, name, **attrs)
      slot = ExperienceAvailability.create!(experience: experience, available_on: date, starts_at: "10:00")
      client = Customer.create!(first_name: name, email: "#{name.downcase}@example.com", customer_type: "individual")
      sejour = Stay.create!(customer: client, arrival_date: date, departure_date: date + 1)
      ExperienceBooking.create!(experience_availability: slot, stay: sejour, participants: 2, **attrs)
    end

    def cards = Nokogiri::HTML(response.body).css(".ui-xb .ui-card").map { |card| card.text.squish }
    def counts = Nokogiri::HTML(response.body).css(".ui-seg-n").map(&:text)

    before do
      book(exp_a, Date.current + 9, "Zoe", status: "confirmed")
      book(exp_b, Date.current + 5, "Ines")
      book(exp_a, Date.current, "Ada", status: "confirmed")
      book(exp_a, Date.current + 3, "Lea", status: "cancelled")
      book(exp_a, Date.current - 8, "Tom", status: "confirmed", outcome: "held")
      book(exp_a, Date.current - 2, "Max", status: "confirmed", outcome: "held")
    end

    it "range l'à venir par activité, la prochaine date d'abord" do
      sign_in admin
      get experience_bookings_path

      expect(cards.size).to eq(2)
      expect(cards.first).to match(/Balade ânes.*Ada.*Lea.*Annulée.*Zoe/)
      expect(cards.last).to match(/Poterie.*Ines.*À valider.*Valider.*Refuser/)
      expect(cards.join).not_to match(/Tom|Max/)
      expect(counts).to eq(%w[3 2])
    end

    it "range le passé à part, la plus récente d'abord" do
      sign_in admin
      get experience_bookings_path(vue: "passees")

      expect(cards.size).to eq(1)
      expect(cards.first).to match(/Max.*A eu lieu.*Tom/)
      expect(cards.first).not_to include("Ada")
    end

    it "reste cloisonné pour un porteur" do
      user_a.update!(new_interface: true, access_roles: %w[porteur])
      book(exp_a, Date.current + 12, "Eva")
      sign_in user_a
      get experience_bookings_path

      expect(cards.join).to include("Balade ânes")
      expect(cards.join).not_to include("Poterie")
      expect(cards.join).to match(/Eva.*Valider.*Refuser/)
      expect(counts).to eq(%w[3 2])
    end
  end

  describe "PATCH /experience_bookings/:id/confirm" do
    it "le porteur valide SA réservation et le client est notifié" do
      sign_in user_a
      expect {
        patch confirm_experience_booking_path(booking_a)
      }.to have_enqueued_mail(ActivitySelectionMailer, :booking_confirmed)
      expect(booking_a.reload).to be_confirmed
    end

    it "un porteur ne peut PAS valider l'activité d'un autre porteur" do
      target = booking_b
      sign_in user_a
      patch confirm_experience_booking_path(target)
      expect(target.reload).to be_pending # inchangé
    end

    # Michael 2026-10-01 : les porteurs ne valident pas encore eux-mêmes ; l'admin
    # régularise depuis la fiche séjour des activités déjà passées.
    context "depuis la fiche séjour, sur un créneau déjà passé" do
      let(:admin) { User.create!(email: "staff@les4sources.be", password: "password123") }
      let(:past_avail) { ExperienceAvailability.create!(experience: exp_a, available_on: Date.today - 5, starts_at: "10:00") }
      let(:past_booking) { ExperienceBooking.create!(experience_availability: past_avail, stay: stay, participants: 2) }

      before { sign_in admin }

      it "confirme, pose « a eu lieu », ne prévient pas le client et rafraîchit les panneaux" do
        expect {
          patch confirm_experience_booking_path(past_booking, from: "stay"),
                headers: { "Accept" => "text/vnd.turbo-stream.html" }
        }.not_to have_enqueued_mail(ActivitySelectionMailer, :booking_confirmed)

        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include("stay_#{stay.id}_activities", "stay_#{stay.id}_payments")
        expect(response.body).to include("elle a eu lieu")
        past_booking.reload
        expect(past_booking).to be_confirmed
        expect(past_booking).to be_held
      end

      it "montre le bouton Valider sur la fiche séjour pour une activité à valider" do
        past_booking
        get stay_path(stay)
        expect(response.body).to include(confirm_experience_booking_path(past_booking, from: "stay"))
      end
    end
  end

  describe "refus (formulaire + application)" do
    it "GET new_refusal affiche le formulaire de raison" do
      sign_in user_a
      get new_refusal_experience_booking_path(booking_a)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Raison du refus")
    end

    it "PATCH refuse avec raison refuse et notifie le client" do
      sign_in user_a
      expect {
        patch refuse_experience_booking_path(booking_a), params: { experience_booking: { refusal_reason: "Complet" } }
      }.to have_enqueued_mail(ActivitySelectionMailer, :booking_refused)
      expect(booking_a.reload).to be_refused
      expect(booking_a.refusal_reason).to eq("Complet")
    end

    it "PATCH refuse SANS raison ré-affiche le formulaire et ne refuse pas" do
      sign_in user_a
      patch refuse_experience_booking_path(booking_a), params: { experience_booking: { refusal_reason: "" } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(booking_a.reload).to be_pending
    end

    it "un porteur ne peut pas refuser l'activité d'un autre porteur" do
      target = booking_b
      sign_in user_a
      patch refuse_experience_booking_path(target), params: { experience_booking: { refusal_reason: "Non" } }
      expect(target.reload).to be_pending
    end
  end
  describe "PATCH /experience_bookings/:id/payout" do
    it "l'équipe nomme qui a tenu la prestation et ce qu'on lui doit" do
      admin = User.create!(email: "staff@les4sources.be", password: "password123")
      sign_in admin
      patch payout_experience_booking_path(booking_a),
            params: { experience_booking: { performed_by_id: porteur_b.id, carrier_fee: "45,50" } }

      expect(booking_a.reload).to have_attributes(performed_by: porteur_b, carrier_fee_cents: 4_550)
      get experience_booking_path(booking_a)
      expect(response.body).to include("Tenue par", "Porteur B")
    end

    it "un porteur ne fixe pas sa rémunération" do
      sign_in user_a
      patch payout_experience_booking_path(booking_a), params: { experience_booking: { carrier_fee: "999" } }

      expect(booking_a.reload.carrier_fee_cents).to be_nil
    end
  end
end
