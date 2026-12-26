# frozen_string_literal: true

module Kitchen
  # Le bilan de la cuisine sur une période, pour l'écran React
  # (app/frontend/pages/kitchen/reporting/show.tsx). Deux chiffres de recette,
  # jamais un seul : le facturé est ce que la cuisine a produit, l'encaissé ce
  # qui est rentré ; la dépense se lit au grand livre.
  class ReportingProps
    def initialize(revenue:, accounting:, from:, to:, helpers:)
      @revenue = revenue
      @accounting = accounting
      @from = from
      @to = to
      @helpers = helpers
    end

    def to_h
      {
        from: from.iso8601, to: to.iso8601,
        periods: periods,
        billed_cents: billed,
        # Sans compte de recette ou de charge désigné, le chiffre MANQUE : un
        # 0 € ressemblerait à une cuisine qui n'a rien encaissé ou rien coûté.
        collected_cents: collected,
        expenses_cents: expenses,
        revenue_account: (accounting.revenue_account.to_s if accounting.revenue_account?),
        expense_accounts: accounting.expense_accounts.map(&:to_s),
        expense_lines: accounting.expense_lines.map { |line| expense_line(line) },
        by_family: groups(revenue.by_family),
        by_person: groups(revenue.by_responsible),
        lines: revenue.lines.map { |line| service_line(line) },
        people: revenue.totals.people,
        urls: { reporting: h.kitchen_reporting_path, board: h.kitchen_orders_path, settings: h.kitchen_settings_path,
                services_csv: h.kitchen_reporting_path(from: from, to: to, format: :csv),
                expenses_csv: h.kitchen_reporting_expenses_path(from: from, to: to, format: :csv) }
      }
    end

    private

    attr_reader :revenue, :accounting, :from, :to

    def h = @helpers
    def billed = revenue.totals.price_cents
    def collected = (accounting.collected_cents if accounting.revenue_account?)
    def expenses = (accounting.expenses_cents if accounting.configured?)
    def date(value) = I18n.l(value, format: "%-d %B %Y")

    def periods
      today = Date.current
      [["Année en cours", today.all_year], ["Année précédente", 1.year.ago.to_date.all_year],
       ["Mois en cours", today.all_month], ["Mois précédent", 1.month.ago.to_date.all_month]].map do |label, range|
        { label: label, href: h.kitchen_reporting_path(from: range.first, to: range.last),
          current: range.first == from && range.last == to }
      end
    end

    def groups(rows)
      rows.map { |name, totals| { name: name, count: totals.count, price_cents: totals.price_cents } }
    end

    def expense_line(line)
      entry = line.journal_entry
      { id: line.id, date: date(entry.entry_date), label: line.label.presence || entry.label,
        account: line.general_account.to_s, third_party: line.third_party&.name, amount_cents: line.signed_cents,
        reference: entry.reference,
        ledger_url: h.finance_ledger_path(general_account_id: line.general_account_id, legal_entity_id: entry.legal_entity_id,
                                          from: entry.entry_date, to: entry.entry_date) }
    end

    def service_line(line)
      { id: line.id, date: line.date ? date(line.date) : "Sans date", moment: line.moment_label,
        client: line.client_label, stay_url: h.stay_path(line.stay_id), kind: line.label, people: line.people,
        price_cents: line.price_cents.to_i, responsible: line.responsible_human&.name,
        status: { kind: KitchenHelper::CLIENT_STATUS_UI.fetch(line.status.to_s, "off"), label: line.status_label } }
    end
  end
end
