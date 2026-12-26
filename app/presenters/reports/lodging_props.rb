module Reports
  # La page d'un hébergement (`reports/lodging`) : occupation et revenus de
  # l'année, mois par mois. Les moyennes viennent de `Lodging` (réservations
  # confirmées seulement).
  class LodgingProps
    include YearProps

    def initialize(lodging, year:, view:)
      @lodging = lodging
      @year = year
      @view = view
    end

    def to_h
      year_props.merge(
        lodging: { id: lodging.id, name: lodging.name },
        months: (1..12).map do |month|
          from = Date.new(year, month, 1)
          month_props(month).merge(days: days_props(month, occupied_days), agenda_url: view.root_path(date: from),
                                   figures: figures(from, from.end_of_month))
        end,
        totals: figures(Date.new(year, 1, 1), Date.new(year, 12, 31)),
        overview_url: view.reports_path(year: year)
      )
    end

    private

    attr_reader :lodging, :year, :view

    def occupied_days
      @occupied_days ||= Reservation.includes(:booking)
                                    .where(date: Date.new(year, 1, 1)..Date.new(year, 12, 31), booking: { status: "confirmed", lodging: lodging })
                                    .pluck(:date).to_set
    end

    def figures(from, to)
      {
        bookings: lodging.count_bookings(from, to),
        people: lodging.count_people(from, to),
        rate: lodging.occupancy_rate(from, to),
        weekend_rate: lodging.occupancy_rate(from, to, weekends_only: true),
        revenue_cents: lodging.revenues(from, to).to_i,
        night_cents: lodging.average_night_revenue(from, to).to_i,
        booking_cents: lodging.average_booking_revenue(from, to).to_i,
        nights: lodging.average_booking_duration(from, to).to_i,
        group_size: lodging.average_booking_people(from, to).to_i,
        beds: lodging.occupied_beds_count(from, to),
        bed_cents: lodging.beds_average_value(from, to).round
      }
    end
  end
end
