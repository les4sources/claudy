module Bookkeeping
  # L'arrêté du mois (`Finance::MonthlyClose`) : le verdict d'abord, puis les
  # étapes. Rien n'est stocké, chaque étape se lit dans la base.
  class MonthlyCloseProps < BaseProps
    CLOSINGS_SHOWN = 6

    def show(month:, steps:)
      closing = MonthClosing.find_by(period_month: month)
      {
        month: month_name(month),
        months: months(month),
        steps: steps.map { |step| step_props(step, month) },
        # L'étape « Le mois est arrêté » n'empêche pas d'arrêter le mois.
        blocking_count: steps.count { |step| step.blocking? && step.key != :closing },
        closing: closing && { date: long_date(closing.closed_at.to_date), by: closing.closed_by.presence, notes: closing.notes.presence },
        closings: MonthClosing.ordered.limit(CLOSINGS_SHOWN).map { |past| closing_props(past) },
        urls: { close: view.finance_close_monthly_close_path(month: value(month)),
                reopen: view.finance_reopen_monthly_close_path(month: value(month)) }
      }
    end

    private

    # Les trois mois passés et le mois en cours, plus celui qu'on regarde s'il
    # est plus ancien.
    def months(month)
      shown = (0..3).map { |back| Date.current.beginning_of_month << back } | [month]
      shown.sort.map { |date| { label: month_name(date).upcase_first, href: url(date), current: date == month } }
    end

    def step_props(step, month)
      path = view.monthly_close_action_path(step, month) unless step.done?
      { key: step.key, title: step.title, detail: step.detail, status: step.status,
        action: path && { label: step.action_label, url: path } }
    end

    def closing_props(closing)
      { id: closing.id, label: closing.label.upcase_first, date: long_date(closing.closed_at.to_date), by: closing.closed_by.presence,
        url: url(closing.period_month) }
    end

    def url(month) = view.finance_monthly_close_path(month: value(month))
    def value(month) = month.strftime("%Y-%m")
  end
end
