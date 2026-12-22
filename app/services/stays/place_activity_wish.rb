module Stays
  # Place un souhait d'activité (Michael, 2026-12-22) : le porteur a dit oui à
  # Malau, on réserve. Le créneau du jour et de l'heure est repris s'il existe,
  # sinon créé pour ce seul groupe (sa capacité = les participants, donc jamais
  # proposé à d'autres). La réservation est confirmée d'office.
  #
  # Le client n'est prévenu que si son séjour est déjà confirmé et le créneau à
  # venir : avant, l'activité part avec la confirmation du séjour.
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
      date  = parse_date(date)
      time  = parse_time(starts_at)
      count = participants.to_i
      raise ServiceError, "Cette activité n'existe plus dans le catalogue." if wish.experience.nil?
      raise ServiceError, "Ce souhait est déjà placé." if wish.experience_booking && !wish.experience_booking.then { |b| b.cancelled? || b.refused? }
      raise ServiceError, "Indique le nombre de participants." unless count.positive?

      ApplicationRecord.transaction do
        @booking = wish.stay.experience_bookings.new(
          experience_availability: slot!(date, time, count), participants: count, status: "confirmed"
        )
        @booking.performed_by = @booking.performer_among_carriers(performed_by_id) if wish.experience.shared?
        # L'équipe passe outre la capacité en connaissance de cause (2026-08-21).
        @booking.capacity_override = true
        save!(@booking)
        wish.update!(experience_booking: @booking, participants: count, wished_on: date, starts_at: time)
        wish.stay.recompute_aggregates!
        wish.stay.set_payment_status
      end

      ActivitySelectionMailer.booking_added_by_team(@booking).deliver_later if notify_customer?
      @booking
    end

    def notify_customer?
      wish.stay.status == "confirmed" && booking.slot_in_the_future? && wish.stay.customer&.email.present?
    end

    private

    def slot!(date, time, count)
      minutes = Experiences::WeekCalendar.parse_time(time)
      slots = wish.experience.experience_availabilities
      existing = slots.where(available_on: date).find { |slot| slot.starts_at_minutes == minutes }
      return existing if existing

      save!(slots.new(available_on: date, starts_at: time, max_participants: count))
    end

    def save!(record)
      return record if record.save

      raise ServiceError, "Impossible de placer l'activité : #{record.errors.full_messages.to_sentence}."
    end

    def parse_date(value)
      value.is_a?(Date) ? value : Date.iso8601(value.to_s)
    rescue Date::Error
      raise ServiceError, "Indique le jour de l'activité."
    end

    # « 10h », « 10h30 », « 10:00 » → « 10:00 ».
    def parse_time(value)
      match = value.to_s.strip.match(/\A(\d{1,2})\s*(?:[h:]\s*(\d{2})?)?\z/i)
      raise ServiceError, "Indique l'heure de début (10h, 10h30)." if match.nil? || match[1].to_i > 23 || match[2].to_i > 59

      format("%02d:%02d", match[1].to_i, match[2].to_i)
    end
  end
end
