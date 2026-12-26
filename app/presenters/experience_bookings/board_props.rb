module ExperienceBookings
  # Ce que reçoit la page « Activités réservées » (`experience_bookings/index`) :
  # une carte par activité, une ligne par réservation. Le tri et les comptes
  # viennent de `ExperienceBookings::Board`.
  class BoardProps
    def initialize(board:, awaiting_outcome_count:, can_decide:, view:)
      @board = board
      @awaiting_outcome_count = awaiting_outcome_count
      @can_decide = can_decide
      @view = view
    end

    def to_h
      {
        past: board.past?,
        views: [
          { label: "À venir", href: view.experience_bookings_path, current: !board.past?, count: board.upcoming_count },
          { label: "Passées", href: view.experience_bookings_path(vue: Board::PAST), current: board.past?, count: board.past_count }
        ],
        pending_count: board.past? ? board.past_pending_count : board.pending_count,
        awaiting_outcome_count: awaiting_outcome_count,
        outcomes_url: view.outcomes_experience_bookings_path,
        groups: board.groups.map { |experience, bookings| group(experience, bookings) }
      }
    end

    private

    attr_reader :board, :awaiting_outcome_count, :can_decide, :view

    def group(experience, bookings)
      {
        id: experience.id,
        name: experience.name,
        carriers: experience.carrier_people.map { |human| AvatarProps.for(human) },
        bookings: bookings.map { |booking| row(booking) }
      }
    end

    # Le nom du porteur est sur la carte ; la ligne ne nomme que qui le
    # remplace, ou qui l'anime quand l'activité est portée à plusieurs.
    def row(booking)
      slot = booking.experience_availability
      decidable = booking.pending? && can_decide
      {
        id: booking.id,
        date: day_label(slot.available_on),
        time: slot.time_label,
        client: booking.stay.customer.name,
        url: view.experience_booking_path(booking),
        participants: booking.participants,
        performer: (booking.performed_by&.name if booking.performed_by_id != booking.experience.human_id),
        to_name: booking.performer_missing? && (booking.pending? || booking.confirmed?),
        refusal_reason: (booking.refusal_reason.presence if booking.refused?),
        status: StatusProps.for(booking),
        confirm_url: (view.confirm_experience_booking_path(booking) if decidable),
        refusal_url: (view.new_refusal_experience_booking_path(booking) if decidable)
      }
    end

    def day_label(date)
      view.l(date, format: date.year == Date.current.year ? "%a %-d %B" : "%a %-d %B %Y").upcase_first
    end
  end
end
