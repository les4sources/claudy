require "rails_helper"

# Une activité portée par plusieurs personnes (Michael, 2026-12-22) : on dit qui
# l'a animée avec les clients, et c'est cette personne qu'on paie.
RSpec.describe "Activité portée à plusieurs", type: :model do
  include ActiveJob::TestHelper

  let(:bene) { Human.create!(name: "Béné", email: "bene@example.com", status: "active") }
  let(:colin) { Human.create!(name: "Colin", email: "colin@example.com", status: "active") }
  let(:seb) { Human.create!(name: "Seb", email: "seb@example.com", status: "active") }
  let(:customer) { Customer.create!(first_name: "Léa", last_name: "Durand", email: "lea@example.com") }
  let(:stay) { Stay.create!(customer: customer, status: "confirmed", arrival_date: Date.current - 3, departure_date: Date.current + 9) }

  def activity(**attrs)
    Experience.create!({ name: "Disc-golf #{SecureRandom.hex(3)}", duration_hours: 2, price_cents: 1000 }.merge(attrs))
  end

  def booking_for(experience, on: Date.current - 2, status: "confirmed", **attrs)
    slot = ExperienceAvailability.create!(experience: experience, available_on: on, starts_at: "10:00")
    stay.experience_bookings.create!(experience_availability: slot, participants: 4, status: status, **attrs)
  end

  let(:shared) { activity(carrier_human_ids: [bene.id, colin.id]) }

  describe "les porteurs" do
    it "gardent human_id quand il n'y en a qu'un, et le vident à plusieurs" do
      single = activity(human: bene)
      expect(single.reload).to have_attributes(human_id: bene.id, carrier_names: "Béné", shared?: false)
      expect(single.experience_carriers.pluck(:human_id)).to eq([bene.id])

      single.update!(carrier_human_ids: ["", bene.id.to_s, colin.id.to_s])
      expect(single.reload).to have_attributes(human_id: nil, carrier_names: "Béné et Colin", shared?: true)

      single.update!(carrier_human_ids: [colin.id])
      expect(single.reload).to have_attributes(human_id: colin.id, carrier_names: "Colin", shared?: false)
    end

    it "remplacent un porteur parmi plusieurs sans repasser par human_id" do
      shared.update!(carrier_human_ids: [colin.id, seb.id])
      expect(shared.reload.carrier_people).to eq([colin, seb])
      expect(shared.carried_by?(bene.id)).to be(false)
      expect(Experience.carried_by(seb.id)).to eq([shared])
    end

    it "exigent au moins une personne" do
      expect(shared.update(carrier_human_ids: [""])).to be(false)
      expect(shared.reload.carrier_people).to eq([bene, colin])
    end
  end

  describe "la tenue" do
    it "ne paie personne tant qu'on n'a pas dit qui l'a animée" do
      booking = booking_for(shared)

      expect(booking.carrier).to be_nil
      expect(booking).to be_performer_missing
      expect { booking.mark_held! }.to raise_error(ExperienceBooking::PerformerMissing, /Béné et Colin/)
      expect(booking.update(outcome: "held")).to be(false)
      expect(booking.reload.outcome).to be_nil

      booking.mark_held!(performed_by: colin)
      expect(booking.reload).to have_attributes(outcome: "held", carrier: colin, carrier_fee_cents: be_positive)
      expect(CarrierStatements::Selection.new(human: colin).bookings).to eq([booking])
      expect(CarrierStatements::Selection.new(human: bene).bookings).to be_empty
    end

    it "refuse d'effacer la personne une fois l'activité tenue" do
      booking = booking_for(shared, performed_by: colin)
      booking.mark_held!
      expect(booking.update(performed_by_id: nil)).to be(false)
    end

    it "accepte « n'a pas eu lieu » sans désigner personne" do
      booking = booking_for(shared)
      booking.mark_no_show!
      expect(booking.reload).to be_no_show
    end
  end

  describe "le passage d'un porteur à plusieurs" do
    it "laisse à l'ancien porteur ce qu'il a animé et validé, relevés compris" do
      experience = activity(human: bene)
      past = booking_for(experience)
      past.mark_held!
      upcoming = booking_for(experience, on: Date.current + 5)
      to_validate = booking_for(experience, on: Date.current + 6, status: "pending")
      CarrierStatements::Generate.new(human: bene, period_from: Date.current - 30, period_to: Date.current).run!

      experience.update!(carrier_human_ids: [bene.id, colin.id])

      expect(past.reload.performed_by).to eq(bene)
      expect(upcoming.reload.performed_by).to eq(bene)
      expect(to_validate.reload.performed_by).to be_nil
    end

    it "remet à désigner les créneaux à venir quand l'ancien porteur s'en va" do
      experience = activity(human: bene)
      past = booking_for(experience)
      upcoming = booking_for(experience, on: Date.current + 5)

      experience.update!(carrier_human_ids: [colin.id, seb.id])

      expect(past.reload.performed_by).to eq(bene)
      expect(upcoming.reload).to be_performer_missing
    end
  end

  it "montre la réservation à chacun de ses porteurs, et les compte tous parmi les porteurs" do
    booking = booking_for(shared)
    expect(ExperienceBooking.visible_to_carrier(bene)).to eq([booking])
    expect(ExperienceBooking.visible_to_carrier(colin)).to eq([booking])
    expect(ExperienceBooking.visible_to_carrier(seb)).to be_empty
    expect(ExperienceBooking.carriers).to contain_exactly(bene, colin)
  end

  it "relance chaque porteur, puis seulement la personne désignée" do
    booking = booking_for(shared)
    result = Activities::OutcomeReminders.new(dry_run: false).run
    expect(result.carriers.size).to eq(2)
    expect(result.bookings_count).to eq(1)
    expect(ActionMailer::Base.deliveries.last(2).flat_map(&:to)).to contain_exactly(bene.email, colin.email)

    booking.update!(performed_by: colin)
    expect(Activities::OutcomeReminders.new.run.carriers).to eq(["Colin — 1 créneau(x)"])
  end

  it "demande la validation à tous les porteurs" do
    booking_for(shared, on: Date.current + 5, status: "pending")
    expect(ActivitySelectionMailer.animateur_notification(stay).to).to contain_exactly(bene.email, colin.email)
  end
end
