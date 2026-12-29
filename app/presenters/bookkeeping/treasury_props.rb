module Bookkeeping
  # Solde et prévisions : la trésorerie de la Fondation en détail. Chaque chiffre
  # du résumé (`Finance::Treasury`) a ici sa liste.
  class TreasuryProps < BaseProps
    STALE_DAYS = 7

    def initialize(view:, treasury:)
      super(view: view)
      @treasury = treasury
    end

    def show
      return { treasury: nil } if @treasury.nil?

      { treasury: {
        history_months: Finance::Treasury::HISTORY_MONTHS, horizon_days: Finance::Treasury::HORIZON_DAYS,
        summary: summary, chart: chart, warnings: warnings, accounts: accounts,
        upcoming: @treasury.upcoming_receivables.map { |receivable| receivable_row(receivable) },
        late: @treasury.late_receivables.map { |receivable| receivable_row(receivable) },
        stale: @treasury.stale_receivables.map { |receivable| receivable_row(receivable) },
        outflows: @treasury.outflows.each_with_index.map { |outflow, index| outflow_row(outflow).merge(key: index) },
        beyond_cents: @treasury.liabilities_beyond_horizon_cents
      }, urls: urls }
    end

    private

    def summary
      lowest = @treasury.lowest_point
      { balance_cents: @treasury.balance_cents, as_of: long_date(@treasury.as_of), incoming_cents: @treasury.incoming_cents,
        late_cents: @treasury.late_cents, outgoing_cents: @treasury.outgoing_cents, lowest_cents: lowest.balance_cents,
        lowest_on: long_date(lowest.date), details: summary_details(lowest) }
    end

    def chart
      Charts::BalanceLine.new(history: @treasury.history, projection: @treasury.projection, today: @treasury.today,
                                       lowest: @treasury.lowest_point).to_props
    end

    # Ce que la courbe ne dit pas : un relevé ancien, un compte qu'on n'additionne
    # pas faute d'avoir été vérifié.
    def warnings
      days = @treasury.as_of && (@treasury.today - @treasury.as_of).to_i
      { stale_days: (days if days && days > STALE_DAYS),
        unverified: @treasury.unanchored_accounts.map do |row|
          { id: row.account.id, name: row.account.name, balance_cents: row.balance_cents, detail: account_detail(row),
            count_url: (view.new_finance_cash_count_path if row.account.kind == "cash") }
        end,
        liabilities: ({ count: @treasury.liabilities.size, retained_cents: @treasury.liabilities_retained_cents, retained: retained_detail, beyond: beyond_detail } if @treasury.liabilities.any?) }
    end

    def accounts
      @treasury.accounts.map do |row|
        { id: row.account.id, name: row.account.name, balance_cents: row.balance_cents, detail: account_detail(row), as_of: long_date(row.as_of),
          verified: row.anchored? ? "#{row.anchor.source} du #{long_date(row.anchor.date)}" : nil }
      end
    end

    # --- Derrière chaque chiffre -------------------------------------------

    def summary_details(lowest)
      late = @treasury.late_receivables.map { |receivable| receivable_part(receivable) }
      { balance: balance_detail, late: parts("Séjours passés pas encore soldés", late),
        incoming: parts("À encaisser", late + @treasury.receivables_in_horizon.map { |receivable| receivable_part(receivable) }),
        outgoing: parts("À payer", @treasury.outflows_in_horizon.map { |outflow| outflow_part(outflow) }), lowest: lowest_detail(lowest) }
    end

    def balance_detail
      parts("Solde disponible", @treasury.anchored_accounts.map { |row| part(row.account.name, row.balance_cents, detail: account_detail(row)) })
    end

    # Un compte vérifié part de son relevé (ou de son comptage), et les lignes
    # arrivées depuis s'y ajoutent ; un compte jamais vérifié n'a que ses lignes.
    def account_detail(row)
      return detail("tresorerie", comptes: row.account.id, au: @treasury.today.iso8601) unless row.anchored?

      anchor = row.anchor
      since = row.balance_cents - anchor.balance_cents
      parts(row.account.name, [part("Selon le #{anchor.source} du #{long_date(anchor.date)}", anchor.balance_cents),
                               (part("Lignes entre cette date et aujourd'hui", since, detail: lines_since(row.account, anchor.date)) unless since.zero?)])
    end

    def lines_since(account, date)
      today = @treasury.today
      return detail("tresorerie", comptes: account.id, du: (date + 1).iso8601, au: today.iso8601) if date <= today

      detail("tresorerie", comptes: account.id, du: (today + 1).iso8601, au: date.iso8601, inverse: "1")
    end

    # Le point bas : le solde d'aujourd'hui, et tout ce qui bouge jusque-là.
    def lowest_detail(lowest)
      start = part("Solde disponible", @treasury.balance_cents, detail: balance_detail)
      return parts("Point bas projeté", [start]) if lowest.balance_cents == @treasury.balance_cents

      moves = @treasury.projection.take_while { |point| point.date <= lowest.date }.flat_map(&:movements)
      parts("Point bas projeté", [start] + moves.map { |move| part(move.label, move.amount_cents, date_label: long_date(move.date)) },
            over: "Au #{long_date(lowest.date)}")
    end

    def retained_detail
      parts("Dettes et litiges sans facture", @treasury.liabilities.map do |liability|
        part(liability.label, liability.remaining_cents, sub: liability.third_party&.name, url: view.edit_finance_liability_path(liability))
      end)
    end

    def beyond_detail
      parts("Au-delà des #{Finance::Treasury::HORIZON_DAYS} jours", @treasury.liability_outflows_beyond_horizon.map { |outflow| outflow_part(outflow) })
    end

    def receivable_part(receivable)
      row = receivable_row(receivable)
      part(row[:name], row[:amount_cents], url: row[:url], sub: row[:dates], date_label: row[:due])
    end

    def outflow_part(outflow)
      row = outflow_row(outflow)
      part(row[:label], row[:amount_cents], url: row[:url], sub: [row[:payee], row[:badge]].compact.join(" · ").presence, date_label: row[:due])
    end

    def receivable_row(receivable)
      stay = receivable.stay
      { id: stay.id, name: stay.decorate.display_name.presence || "Séjour ##{stay.id}", url: view.stay_path(stay),
        dates: [stay.arrival_date, stay.departure_date].compact.map { |date| long_date(date) }.join(" → "),
        due: long_date(receivable.due_on), beyond: receivable.due_on > @treasury.horizon_end, amount_cents: receivable.amount_cents }
    end

    def outflow_row(outflow)
      row = if outflow.liability? then liability_row(outflow.liability)
            elsif outflow.recurring? then expense_row(outflow.recurring_expense)
            else payable_row(outflow.payable)
            end
      row.merge(due: long_date(outflow.due_on), amount_cents: outflow.amount_cents)
    end

    def liability_row(liability)
      { label: liability.label, url: view.edit_finance_liability_path(liability), badge: liability.kind_label, payee: liability.third_party&.name }
    end

    def expense_row(expense)
      { label: expense.label, url: view.edit_finance_recurring_expense_path(expense), badge: "Charge fixe", payee: expense.third_party&.name }
    end

    def payable_row(payable)
      { label: payable.payable_label, url: payable.payable_path, badge: nil, payee: payable.payable_beneficiary.presence }
    end

    def urls
      { coda: view.finance_coda_imports_path, payables: view.finance_payables_path, liabilities: view.finance_liabilities_path,
        recurring_expenses: view.finance_recurring_expenses_path, unallocated: view.finance_unallocated_cash_entries_path }
    end
  end
end
