module ExperienceBookings
  # La fiche d'une réservation (`experience_bookings/show`) : ce qu'on en sait,
  # ce qu'elle rapporte à qui l'a tenue, son fil de commentaires.
  class ShowProps
    def initialize(booking:, current_user:, view:)
      @booking = booking
      @experience = booking.experience
      @current_user = current_user
      @view = view
    end

    def to_h
      slot = booking.experience_availability
      {
        name: experience.name,
        date: view.l(slot.available_on, format: "%-d %B %Y"),
        time: slot.time_label,
        participants: booking.participants,
        duration: booking.effective_duration,
        standard_duration: (ExperienceBooking.format_duration(booking.standard_duration_minutes) if booking.duration_adjusted? && booking.standard_duration_minutes),
        stay: { label: booking.stay.customer&.name.presence || "Séjour ##{booking.stay_id}", url: view.stay_path(booking.stay) },
        carriers: experience.carrier_names,
        shared: experience.shared?,
        performer: booking.performed_by&.name,
        performer_missing: booking.performer_missing?,
        fee_cents: booking.carrier_fee_cents,
        statement: booking.carrier_statement&.reference,
        status: StatusProps.for(booking),
        refusal_reason: booking.refusal_reason.presence,
        payout: payout,
        thread: Comments::ThreadProps.new(commentable: booking, current_user: current_user, view: view).to_h,
        board_url: view.experience_bookings_path
      }
    end

    private

    attr_reader :booking, :experience, :current_user, :view

    # Réservé à l'équipe, et figé dès que la prestation est sur un relevé.
    def payout
      return if current_user&.restricted_to_own_activities? || booking.carrier_statement.present?

      {
        url: view.payout_experience_booking_path(booking),
        performed_by_id: booking.performed_by_id.to_s,
        people: (experience.carrier_people + Human.order(:name)).uniq.map { |human| { value: human.id.to_s, label: human.name } },
        default_performer: experience.shared? ? nil : experience.human&.name || "le porteur de l’activité"
      }
    end
  end
end
