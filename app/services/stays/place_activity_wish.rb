module Stays
  # Place un souhait d'activité (Michael, 2026-12-22) : le porteur a dit oui à
  # Malau, on réserve au jour et à l'heure convenus (`Activities::GroupSlot`).
  # La réservation est confirmée d'office, et le client prévenu s'il y a lieu
  # (`ExperienceBooking#tell_customer?`).
  class PlaceActivityWish < ServiceBase
    attr_reader :wish, :booking

    def initialize(wish:)
      @wish = wish
    end

    def run(...)
      catch_error(context: { wish_id: wish.id }) { run!(...) }
    end

    # `performed_by_id` : qui l'anime, quand l'activité est portée à plusieurs.
    def run!(date:, starts_at:, participants:, performed_by_id: nil)
      count = participants.to_i
      raise ServiceError, "Cette activité n'existe plus dans le catalogue." if wish.experience.nil?
      raise ServiceError, "Ce souhait est déjà placé." if wish.experience_booking && !wish.experience_booking.then { |b| b.cancelled? || b.refused? }

      ApplicationRecord.transaction do
        slot = Activities::GroupSlot.find_or_create!(experience: wish.experience, date: date, starts_at: starts_at, participants: count)
        @booking = wish.stay.experience_bookings.new(
          experience_availability: slot, participants: count, status: "confirmed"
        )
        @booking.performed_by = @booking.performer_among_carriers(performed_by_id) if wish.experience.shared?
        # L'équipe passe outre la capacité en connaissance de cause (2026-08-21).
        @booking.capacity_override = true
        save!(@booking)
        wish.update!(experience_booking: @booking, participants: count, wished_on: slot.available_on, starts_at: slot.starts_at)
        wish.stay.recompute_aggregates!
        wish.stay.set_payment_status
      end

      ActivitySelectionMailer.booking_added_by_team(@booking).deliver_later if notify_customer?
      @booking
    end

    def notify_customer? = booking.tell_customer?

    private

    def save!(record)
      return record if record.save

      raise ServiceError, "Impossible de placer l'activité : #{record.errors.full_messages.to_sentence}."
    end
  end
end
