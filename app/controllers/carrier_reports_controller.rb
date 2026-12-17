# Reporting › Porteurs (Michael, 2026-12-17) : sur une année, ce qui est dû aux
# porteurs d'activité et ce qui leur a déjà été relevé et payé. Écran React
# (app/frontend/pages/carrier_reports/show.tsx) ; le calcul vit dans
# `Reports::CarrierYear`. Lecture seule : les relevés se génèrent, s'émettent
# et se paient dans Comptabilité › Porteurs.
#
# Pas d'`access_section` : réservé aux Sourciers, comme tout le Reporting.
class CarrierReportsController < InertiaController
  before_action :set_reporting_navigation

  def show
    year = params.fetch(:year, Date.current.year).to_i
    report = Reports::CarrierYear.new(year: year)
    statements_readable = helpers.section_readable?(:accounting)

    render inertia: {
      year: year,
      previous_year: (year - 1 if year > ENV["REPORTS_FIRST_YEAR"].to_i),
      next_year: year + 1,
      totals: sums_props(report.totals),
      months: report.by_month.map { |month, sums| sums_props(sums).merge(label: I18n.l(Date.new(year, month, 1), format: "%B").capitalize) },
      carriers: report.rows.map { |row| carrier_props(row, statements_readable) },
      statements_url: (finance_carrier_statements_path if statements_readable),
      outcomes_url: (outcomes_experience_bookings_path if helpers.section_readable?(:events))
    }
  end

  private

  # La barre « Reporting » et l'onglet courant de la coquille v2, comme les
  # autres écrans du reporting (`ReportsController#set_presenters`).
  def set_reporting_navigation
    @reports_view = true
    @home_view = true
  end

  def sums_props(sums)
    {
      paid_cents: sums.cents("paid"),
      issued_cents: sums.cents("issued"),
      draft_cents: sums.cents("draft"),
      pending_cents: sums.cents("pending"),
      to_confirm_cents: sums.cents("to_confirm"),
      to_confirm_count: sums.count("to_confirm"),
      owed_cents: sums.owed_cents,
      total_cents: sums.total_cents,
      prestations: sums.prestations,
      missing_fee: sums.missing_fee
    }
  end

  def carrier_props(row, statements_readable)
    human = row.human
    {
      id: human&.id,
      name: human&.name || "Porteur supprimé",
      payee: human&.carrier_payee&.name,
      sums: sums_props(row.sums),
      statements: row.statements.map { |statement| statement_props(row, statement, statements_readable) },
      unreported: row.unreported.map { |item| item_props(item) }
    }
  end

  def statement_props(row, statement, statements_readable)
    in_year = row.statement_items(statement)
    {
      id: statement.id,
      reference: statement.reference,
      period: statement.period_label,
      state: statement.status,
      prestations: in_year.size,
      year_cents: in_year.sum { |item| item.fee_cents.to_i },
      total_cents: statement.total_fee_cents,
      remaining_cents: (statement.remaining_cents if statement.issued?),
      payee: (statement.payee_name if statement.paid_through?),
      url: (finance_carrier_statement_path(statement) if statements_readable)
    }
  end

  def item_props(item)
    {
      id: item.booking_id,
      date: item.date && I18n.l(item.date, format: "%-d %b"),
      label: item.label,
      fee_cents: item.fee_cents,
      state: item.state
    }
  end
end
