module ExperienceBookings
  # Où en est une réservation, en une pastille : son verdict quand il est posé,
  # sinon son statut.
  module StatusProps
    KINDS = { "pending" => "wait", "confirmed" => "ok", "refused" => "no" }.freeze

    def self.for(booking)
      return { kind: "ok", label: "A eu lieu" } if booking.held?
      return { kind: "off", label: "N’a pas eu lieu" } if booking.no_show?

      { kind: KINDS.fetch(booking.status, "off"), label: booking.status_label }
    end
  end
end
