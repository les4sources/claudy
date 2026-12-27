module Bookings
  # La liste des anciennes réservations (`bookings/index`, `bookings/past`,
  # `space_bookings/index`, `space_bookings/past`), une seule page React.
  class ListProps < BaseProps
    def to_h(records, kind:, past:)
      {
        kind: kind,
        past: past,
        bookings: records.map { |record| row(record) },
        total: past ? records.total_entries : records.size,
        page: past ? records.current_page : 1,
        pages: past ? records.total_pages : 1,
        per_page: past ? records.per_page : nil,
        kinds: [
          { label: "Hébergements", href: past ? view.past_bookings_path : view.bookings_path, current: kind == "lodging" },
          { label: "Espaces", href: past ? view.past_space_bookings_path : view.space_bookings_path, current: kind == "space" }
        ],
        periods: [
          { label: "À venir", href: index_path(kind), current: !past },
          { label: "Passées", href: past_path(kind), current: past }
        ],
        urls: { stays: view.stays_path, list: past ? past_path(kind) : index_path(kind) }
      }
    end

    private

    def index_path(kind) = kind == "space" ? view.space_bookings_path : view.bookings_path
    def past_path(kind) = kind == "space" ? view.past_space_bookings_path : view.past_bookings_path

    # Un séjour vivant ouvre sa fiche ; sans lui, la vieille réservation reste
    # consultable (issue #99).
    def row(record)
      stay = record.stay
      {
        id: record.id,
        name: name(record),
        url: stay ? view.stay_path(stay) : view.polymorphic_path(record),
        stay: stay.present?,
        platform: platform(record),
        dates: dates(record),
        length: space?(record) ? record.decorate.duration.upcase_first : count((record.to_date - record.from_date).to_i, "nuit"),
        place: place(record),
        status: status(record),
        muted: record.deleted? || record.status.in?(%w[canceled cancelled declined]),
        payment: (BaseProps.payment(record) if record.confirmed?),
        invoice: (INVOICES[record.invoice_status] if record.confirmed?),
        public_url: space?(record) ? view.public_space_booking_path(record.token) : view.public_booking_path(record.token)
      }
    end

    def place(record)
      return record.space_reservations.filter_map { |r| r.space&.name }.uniq.to_sentence if space?(record)

      record.lodging&.name || record.reservations.filter_map { |r| r.room&.name }.uniq.to_sentence
    end
  end
end
