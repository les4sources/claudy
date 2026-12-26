module Reports
  # Reporting › Activités (`reports/activities`) : réservations, participants,
  # chiffre d'affaires et rémunération des porteurs, par activité et par mois.
  # Le calcul vit dans `Reports::ActivityReport`.
  class ActivitiesProps
    include YearProps

    def initialize(year:, view:)
      @year = year
      @view = view
      @report = ActivityReport.new(year: year)
    end

    def to_h
      year_props.merge(
        totals: totals_props(report.totals),
        pending: totals_props(report.pending_totals),
        outcomes: report.outcomes,
        experiences: report.by_experience.map { |row| row_props(row) },
        months: report.by_month.map { |month, totals| month_props(month).merge(totals: totals_props(totals)) },
        outcomes_url: view.outcomes_experience_bookings_path
      )
    end

    private

    attr_reader :year, :view, :report

    def totals_props(totals)
      {
        bookings: totals.bookings, participants: totals.participants, average: totals.average_participants,
        revenue_cents: totals.revenue_cents, carrier_cents: totals.carrier_fee_cents, margin_cents: totals.margin_cents,
        missing_fee: totals.missing_fee
      }
    end

    def row_props(row)
      {
        id: row.experience&.id, name: row.name, color: row.color, carriers: row.experience&.carrier_names,
        url: (view.experience_path(row.experience) unless row.deleted?),
        share: report.share_of(row).to_f, totals: totals_props(row.totals)
      }
    end
  end
end
