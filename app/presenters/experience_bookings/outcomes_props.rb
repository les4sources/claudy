module ExperienceBookings
  # « À confirmer » : ce qui a été confirmé, est passé, et n'a pas encore dit
  # s'il a eu lieu (`experience_bookings/outcomes`). `bulk` : l'admin global
  # tranche plusieurs lignes d'un geste.
  class OutcomesProps
    def initialize(bookings:, bulk:, view:)
      @bookings = bookings
      @bulk = bulk
      @view = view
    end

    def to_h
      {
        bookings: @bookings.map { |booking| row(booking) },
        bulk_url: (@view.bulk_outcome_experience_bookings_path if @bulk),
        board_url: @view.experience_bookings_path
      }
    end

    private

    def row(booking)
      slot = booking.experience_availability
      {
        id: booking.id,
        name: booking.experience.name,
        date: (@view.l(slot.available_on, format: "%-d %B %Y") if slot.available_on),
        time: slot.time_label,
        participants: booking.participants,
        client: booking.stay&.customer&.name,
        # Portée à plusieurs sans personne désignée : il faut dire qui l'a animée.
        carriers: (booking.experience.carrier_people.map { |human| AvatarProps.for(human).merge(id: human.id) } if booking.performer_missing?),
        url: @view.record_outcome_experience_booking_path(booking)
      }
    end
  end
end
