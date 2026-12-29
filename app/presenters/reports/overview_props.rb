module Reports
  # Reporting › Finances (`reports/index`) : le chiffre d'affaires de l'accueil
  # mois par mois, l'occupation de chaque lieu, les deux graphes de l'année
  # (`Reports::AnnualBreakdown`), l'origine des réservations et le coworking.
  class OverviewProps
    include YearProps

    ORIGINS = {
      "airbnb" => ["Airbnb", "Réservations venues d’Airbnb"],
      "bookingdotcom" => ["Booking.com", "Réservations venues de Booking.com"],
      "direct" => ["Direct", "Réservations encodées dans Claudy"]
    }.freeze
    WEB_ORIGIN = ["Web", "Réservations venues du formulaire en ligne"].freeze

    def initialize(year:, view:)
      @year = year
      @view = view
      @breakdown = AnnualBreakdown.new(year: year)
    end

    def to_h
      year_props.merge(
        months: months,
        lodgings: lodgings,
        spaces: spaces,
        lodging_series: breakdown.lodging_series.map { |serie| { label: serie.label, color: serie.color, monthly_cents: serie.monthly_cents } },
        activity_slices: breakdown.activity_slices.map { |slice| slice_props(slice) },
        origins: origins,
        coworking: coworking
      )
    end

    private

    attr_reader :year, :view, :breakdown

    def year_range = Date.new(year, 1, 1)..Date.new(year, 12, 31)

    def bookings = Booking.where(status: "confirmed", from_date: year_range)

    def by_month(scope, column) = scope.group(Arel.sql("EXTRACT(MONTH FROM #{column})::integer"))

    def months
      lodging_cents = by_month(bookings.earning, "from_date").sum(:price_cents)
      space_cents = by_month(SpaceBooking.earning.where(status: "confirmed", from_date: year_range), "from_date").sum(:price_cents)
      # Repas, buffets et apéros facturables, à la date de la prestation (ou, à
      # défaut, de l'arrivée).
      kitchen_cents = KitchenRevenue.revenue_by_month(year)

      (1..12).map do |month|
        month_props(month).merge(
          lodging_cents: lodging_cents[month].to_i, space_cents: space_cents[month].to_i,
          kitchen_cents: kitchen_cents[month].to_i, beds: beds_by_month[month]
        )
      end
    end

    # Une nuit d'une personne = un lit occupé, comptée au mois de la nuit.
    def beds_by_month
      @beds_by_month ||= bookings.each_with_object(Hash.new(0)) do |booking, counts|
        people = booking.adults + booking.children
        (booking.from_date...booking.to_date).each { |night| counts[night.month] += people }
      end
    end

    def lodgings
      occupied = occupied_days(Reservation.eager_load(:booking).where(date: year_range, bookings: { status: "confirmed" }), "bookings.lodging_id")
      revenues = bookings.earning.group(:lodging_id, Arel.sql("EXTRACT(MONTH FROM from_date)::integer")).sum(:price_cents)

      Lodging.where(show_on_reports: true).order(:id).map do |lodging|
        place_props(lodging, occupied[lodging.id]) { |month| { revenue_cents: revenues[[lodging.id, month]].to_i } }
          .merge(url: view.lodging_reports_path(lodging, year: year))
      end
    end

    def spaces
      occupied = occupied_days(SpaceReservation.eager_load(:space_booking).where(date: year_range, space_bookings: { status: "confirmed" }), "space_reservations.space_id")
      Space.order(:id).map { |space| place_props(space, occupied[space.id]) }
    end

    # { id du lieu => ensemble des jours occupés de l'année }
    def occupied_days(scope, column)
      date = "#{scope.klass.table_name}.date"
      scope.distinct.pluck(Arel.sql(column), Arel.sql(date))
           .each_with_object(Hash.new { |hash, key| hash[key] = Set.new }) { |(id, day), days| days[id] << day }
    end

    def place_props(place, occupied)
      cells = (1..12).map do |month|
        days = days_props(month, occupied)
        cell = { days: days, rate: days.count { |day| day[:busy] } * 100 / days.size }
        block_given? ? cell.merge(yield(month)) : cell
      end
      { id: place.id, name: place.name, months: cells }
    end

    def slice_props(slice)
      note = if slice.missing_account? then "compte comptable introuvable"
             elsif slice.missing_accounting? then "pas encore encodé en comptabilité"
             end
      { label: slice.label, color: slice.color, amount_cents: slice.amount_cents.to_i, note: note }
    end

    def origins
      sums = bookings.earning.group(:platform).sum(:price_cents)
      sums.group_by { |platform, _| ORIGINS.fetch(platform, WEB_ORIGIN) }
          .map { |(label, hint), rows| { label: label, hint: hint, amount_cents: rows.sum(&:last) } }
          .sort_by { |row| -row[:amount_cents] }
    end

    # Le coworking vit à part des séjours (epic #126) : journées-bureau
    # réservées, packs PAYÉS achetés dans l'année, et l'état courant des packs,
    # tous millésimes confondus. Les packs remboursés sortent d'office
    # (suppression douce).
    def coworking
      days = by_month(CoworkingReservation.between(year_range.first, year_range.last), "date").count
      paid = CoworkingPack.where(purchased_at: year_range.first.beginning_of_day..year_range.last.end_of_day).select(&:paid?)
      revenue = paid.group_by { |pack| pack.purchased_at.month }.transform_values { |packs| packs.sum(&:price_cents) }
      active = CoworkingPack.active.select(&:paid?)

      {
        active_packs: active.size,
        days_remaining: active.sum(&:days_remaining),
        months: (1..12).map { |month| month_props(month).merge(days: days[month].to_i, revenue_cents: revenue[month].to_i) }
      }
    end
  end
end
