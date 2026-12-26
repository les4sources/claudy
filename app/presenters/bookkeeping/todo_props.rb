module Bookkeeping
  # Comptabilité, « À faire » (Michael, 2026-11-12) : la page des comptables.
  # Les files dans l'ordre du circuit (`Finance::AccountingTodo`), ce que la loi
  # demande sous 30 jours, la caisse et les repères.
  class TodoProps < BaseProps
    DEADLINE_DAYS = 30
    DEADLINES_SHOWN = 4
    # Au-delà d'une semaine sans comptage, la caisse du bar attend.
    STALE_COUNT_DAYS = 7

    def index
      { todo: Finance::AccountingTodo.new.items.map { |item| item_props(item) }, deadlines: deadlines, cash: cash,
        references: references, urls: { guide: view.finance_guide_path, deadlines: view.finance_compliance_deadlines_path } }
    end

    private

    def item_props(item)
      { label: item.label, detail: item.detail, count: item.count, state: item.state, url: item.path }
    end

    def deadlines
      soon = ComplianceDeadline.outstanding.where(due_on: ..(Date.current + DEADLINE_DAYS)).ordered
                               .includes(compliance_obligation: :legal_entity)
      soon.first(DEADLINES_SHOWN).map do |deadline|
        { id: deadline.id, title: deadline.display_title, entity: deadline.legal_entity.form_label, late: deadline.overdue?,
          date: long_date(deadline.due_on), url: view.finance_compliance_deadline_path(deadline) }
      end
    end

    # Le rappel de comptage (epic #243) : seul un comptage VALIDÉ compte, un
    # brouillon est un comptage qu'on n'a pas fini.
    def cash
      last = CashCount.validated.ordered.first
      return { cents: nil, note: "Jamais comptée : compter maintenant", stale: true, url: view.new_finance_cash_count_path } if last.nil?

      days = (Date.current - last.counted_on).to_i
      stale = days > STALE_COUNT_DAYS
      { cents: last.counted_cents, note: view.accounting_counted_ago(days).upcase_first, stale: stale,
        url: stale ? view.new_finance_cash_count_path : view.finance_cash_counts_path }
    end

    def references
      [["Plan comptable", view.finance_general_accounts_path, GeneralAccount.actives.count],
       ["Grand livre", view.finance_ledger_path, JournalEntry.count],
       ["Exercices ouverts", view.finance_fiscal_years_path, FiscalYear.opened.count],
       ["Comptes annuels", view.finance_annual_accounts_path, nil],
       ["Budget", view.finance_budget_path, nil],
       ["Dettes et litiges", view.finance_liabilities_path, nil],
       ["Guide de la compta", view.finance_guide_path, nil]].map { |label, url, count| { label: label, url: url, count: count } }
    end
  end
end
