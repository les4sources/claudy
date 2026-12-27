module Bookings
  # La fiche d'une ancienne réservation (`bookings/show`, `space_bookings/show`).
  # Elle se consulte ; tout se modifie, paiements compris, depuis son séjour.
  class SheetProps < BaseProps
    OPTIONS = {
      option_partyhall: "Location de la salle", option_pizza_party: "Pizza Party", option_bread: "Pain",
      option_babysitting: "Baby-sitting", option_discgolf: "Initiation au disc-golf", wifi: "Wifi",
      option_kitchenware: "Vaisselle", option_beamer: "Projecteur", option_wifi: "Wifi", option_tables: "Tables"
    }.freeze

    def to_h(record)
      stay = record.stay
      {
        kind: space?(record) ? "space" : "lodging",
        name: name(record),
        dates: dates(record),
        status: status(record),
        deleted: record.deleted?,
        platform: platform(record),
        contact: contact(record),
        people: people(record),
        place: (record.lodging&.name unless space?(record)),
        arrival: hour(space?(record) ? record.arrival_time : record.estimated_arrival),
        departure: hour(record.departure_time),
        options: OPTIONS.filter_map { |key, label| label if record.has_attribute?(key) && record.public_send("#{key}?") },
        days: days(record),
        comments: (record.comments.presence unless space?(record)),
        # Texte riche, assaini par Action Text.
        public_notes_html: record.public_notes.to_s.presence,
        notes: record.notes.presence,
        money: money(record),
        payments: space?(record) ? [] : payments(record),
        views: (page_views(record) unless space?(record)),
        event: (event(record.event) if space?(record) && record.event),
        urls: urls(record, stay)
      }
    end

    private

    def contact(record)
      { name: full_name(record).presence, email: record.email.presence, phone: record.phone.presence }
    end

    def people(record)
      return record.persons.presence&.to_s if space?(record)

      [[record.adults, "adulte"], [record.children, "enfant"], [record.babies, "bébé"]]
        .filter_map { |number, noun| count(number, noun) if number.to_i.positive? }.to_sentence.presence
    end

    def days(record)
      reservations = space?(record) ? record.space_reservations.includes(:space) : record.reservations.includes(:room)
      reservations.group_by(&:date).sort.map do |date, nights|
        places = nights.filter_map { |night| space?(record) ? night.space&.name : night.room&.name }
        { date: view.l(date, format: "%A %-d %B %Y").upcase_first, places: places.uniq.to_sentence, url: view.day_details_path(date: date.iso8601) }
      end
    end

    def money(record)
      base = { status: BaseProps.payment(record), invoice: INVOICES[record.invoice_status], method: method_label(record.payment_method) }
      unless space?(record)
        return base.merge(price_cents: (record.price_cents unless record.undefined_price?), paid_cents: record.payments.sum(:amount_cents))
      end

      base.merge(price_cents: record.price_cents, paid_cents: record.paid_amount_cents, advance_cents: record.advance_amount_cents,
                 deposit_cents: record.deposit_amount_cents, tier: record.tier.to_s.upcase_first.presence,
                 duration: record.decorate.duration.upcase_first)
    end

    def method_label(value)
      { "cash" => "En liquide", "bank_transfer" => "Virement bancaire", "airbnb" => "Via Airbnb", "bookingdotcom" => "Via Booking.com" }[value]
    end

    def payments(record)
      record.payments.order(:created_at).decorate.map do |payment|
        { id: payment.id, date: long(payment.effective_date), method: payment.payment_method, amount_cents: payment.amount_cents,
          status: Payments::PageProps::STATUSES[payment.object.status], url: view.payment_path(payment.object) }
      end
    end

    # La personne a-t-elle ouvert sa page ? (issue #16)
    def page_views(record)
      seen = record.page_views.order(:created_at).pluck(:created_at)
      return { count: 0 } if seen.empty?

      { count: seen.size, days: seen.map(&:to_date).uniq.size, first: moment(seen.first), last: moment(seen.last) }
    end

    def event(event) = { name: event.name, url: view.event_path(event) }

    def urls(record, stay)
      {
        index: space?(record) ? view.space_bookings_path : view.bookings_path,
        stay: (view.stay_path(stay) if stay),
        edit: (view.edit_stay_path(stay) if stay && !record.deleted?),
        agenda: view.root_path(date: record.from_date),
        destroy: (view.polymorphic_path(record) unless record.deleted?),
        public: space?(record) ? view.public_space_booking_path(record.token) : view.public_booking_path(record.token)
      }
    end

    # Un champ libre : « 16:00 » devient « 16h », « en soirée » reste tel quel.
    def hour(value) = value.to_s.match?(/\A\d{1,2}:\d{2}\z/) ? ShortHour.call(value) : value.presence
    def moment(time) = "#{long(time.to_date)} à #{ShortHour.call(time.strftime('%H:%M'))}"
  end
end
