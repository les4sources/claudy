module Teams
  # Les comptes du pôle en tête de sa page (Michael, 2026-10-18). Trois
  # questions : comment va le pôle, où en est-il de son budget, qu'attend-on de
  # lui. Tout est calculé par `Teams::Accounts`.
  class AccountsProps
    HEALTH = { good: "ok", watch: "todo", alert: "no", none: "off" }.freeze
    INVOICES_LIMIT = 6

    def initialize(view:, accounts:)
      @view = view
      @accounts = accounts
    end

    def to_h
      {
        year: accounts.year,
        current_year: accounts.current_year?,
        elapsed_percent: (accounts.elapsed_ratio * 100).round,
        sub_teams: accounts.sub_teams.map(&:name),
        gaps: gaps,
        health: health,
        budget: budget,
        to_validate: to_validate,
        in_preparation: {
          invoices_cents: accounts.upcoming_invoices_cents - accounts.invoices_to_validate_lines_cents,
          expense_reports_cents: accounts.upcoming_expense_reports_cents
        },
        months: accounts.months.map { |month| { revenue_cents: month.revenue_cents, expense_cents: month.expense_cents } },
        by_team: accounts.sub_team_rows.map { |row| by_team(row) },
        movements: accounts.recent_allocations.map { |allocation| movement(allocation) },
        urls: urls
      }
    end

    private

    attr_reader :view, :accounts

    delegate :team, :year, to: :accounts

    # Sans ce rappel, les chiffres ont l'air complets alors qu'une part de
    # l'argent n'a été rattachée à aucun pôle.
    def gaps
      return unless accounts.incomplete?

      unassigned = accounts.unassigned_totals
      { pending_count: accounts.pending_entries_count,
        unassigned: (totals(unassigned) if unassigned.any?) }
    end

    def health
      { kind: HEALTH.fetch(accounts.health.level), label: accounts.health.label,
        net_cents: accounts.net_cents, **totals(accounts.totals),
        upcoming_cents: accounts.upcoming_cents, projected_net_cents: accounts.projected_net_cents,
        previous: (totals(accounts.previous_totals).merge(net_cents: accounts.previous_totals.net_cents) if accounts.previous_totals.any?) }
    end

    def budget
      budget = accounts.budget
      return unless budget

      { **totals(budget), net_cents: budget.net_cents, expected_net_cents: accounts.expected_net_cents,
        notes: budget.notes.presence, detailed: budget.detailed }
    end

    def to_validate
      invoices = accounts.invoices_to_validate
      {
        count: invoices.size,
        total_cents: accounts.invoices_to_validate_cents,
        invoices: invoices.first(INVOICES_LIMIT).map do |invoice|
          { id: invoice.id, name: invoice.third_party&.name.presence || "Fournisseur", url: view.finance_purchase_invoice_path(invoice),
            date: long_date(invoice.issued_on), total_cents: invoice.total_cents,
            team: (invoice.validation_team&.name if invoice.validation_team_id != team.id) }
        end
      }
    end

    def by_team(row)
      own = row.team == team
      { id: row.team.id, name: own ? "#{row.team.name} (en propre)" : row.team.name,
        url: (view.team_path(row.team, year: year) unless own), **totals(row.totals), net_cents: row.totals.net_cents }
    end

    def movement(allocation)
      { id: allocation.id, date: long_date(allocation.cash_entry.entry_date),
        label: allocation.label.presence || allocation.cash_entry.label,
        team: (allocation.team&.name if allocation.team_id != team.id),
        account_code: allocation.general_account.code, account_name: allocation.general_account.name,
        amount_cents: allocation.amount_cents }
    end

    # Ce qui mène à la Comptabilité ne se propose qu'à qui peut l'ouvrir.
    def urls
      budgeted = accounts.budget&.detailed
      {
        previous: view.team_path(team, year: year - 1), current: view.team_path(team, year: year), next: view.team_path(team, year: year + 1),
        budget: (view.edit_team_budget_path(team, year) unless budgeted),
        budget_detail: (view.finance_budget_path(year: year) if budgeted && accounting?),
        unallocated: (view.finance_unallocated_cash_entries_path if accounting?),
        to_validate: (view.finance_purchase_invoices_path(status: "to_validate", team_id: team.id) if accounting?),
        analytic_balance: (view.finance_analytic_balance_path(from: accounts.period.begin, to: accounts.period.end) if accounting?)
      }
    end

    def accounting? = view.section_readable?(:accounting)
    def totals(totals) = { revenue_cents: totals.revenue_cents, expense_cents: totals.expense_cents }
    def long_date(date) = date && I18n.l(date, format: "%-d %B %Y")
  end
end
