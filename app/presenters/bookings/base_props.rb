module Bookings
  # Le socle des réservations d'avant les séjours : hébergements (`Booking`) et
  # espaces (`SpaceBooking`) se lisent sur les mêmes écrans. Tout se modifie
  # depuis le séjour ; ici on consulte.
  class BaseProps
    STATUSES = {
      "confirmed" => { kind: "ok", label: "Confirmée" },
      "pre_confirmed" => { kind: "pre", label: "Pré-confirmée" },
      "pending" => { kind: "wait", label: "En attente" },
      "canceled" => { kind: "no", label: "Annulée" },
      "cancelled" => { kind: "no", label: "Annulée" },
      "declined" => { kind: "no", label: "Refusée" }
    }.freeze
    INVOICES = {
      "requested" => { kind: "todo", label: "Facture à fournir" },
      "sent" => { kind: "ok", label: "Facturée" }
    }.freeze

    # L'état du paiement, dit pareil sur la fiche du jour (`Days::PageProps`).
    def self.payment(record) = Payments::PageProps::BOOKING_STATUSES[record.payment_status]

    def initialize(view:)
      @view = view
    end

    private

    attr_reader :view

    def name(record)
      record.group_name.presence || full_name(record).presence || "Sans nom"
    end

    def full_name(record) = [record.firstname, record.lastname].compact_blank.join(" ")

    def status(record)
      return { kind: "off", label: "Supprimée" } if record.deleted?

      STATUSES.fetch(record.status) { { kind: "off", label: record.status.to_s } }
    end

    def platform(record)
      value = record.try(:platform)
      value if value.in?(StayDecorator::PLATFORM_ICONS)
    end

    def space?(record) = record.is_a?(SpaceBooking)

    # « 2 → 4 octobre 2026 » ; un seul jour se dit seul.
    def dates(record)
      from, to = record.from_date, record.to_date
      return long(from) if from == to

      short = if from.year != to.year then "%-d %B %Y" else (from.month == to.month ? "%-d" : "%-d %B") end
      "#{view.l(from, format: short)} → #{long(to)}"
    end

    def long(date) = view.l(date, format: "%-d %B %Y")
    def count(number, noun) = "#{number} #{noun}#{'s' if number > 1}"
  end
end
