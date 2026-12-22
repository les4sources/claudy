module Finance
  # Comptabilité › Banque › Rapprochement bancaire (Michael, 2026-12-22, pour
  # clôturer 2026) : par structure et à une date, le solde de chaque compte de
  # banque et de caisse selon le relevé, contre le grand livre, et de quoi
  # l'écart est fait. Lecture seule ; le calcul vit dans
  # `Accounting::BankReconciliation`. Écran React
  # (`app/frontend/pages/finance/bank_reconciliations/show.tsx`).
  class BankReconciliationsController < InertiaController
    access_section :accounting

    before_action :set_accounting_shell

    def show
      entities = LegalEntity.actives.ordered.to_a
      entity = entities.find { |e| e.id == params[:legal_entity_id].to_i } || entities.first
      date = parsed_date(params[:date]) || Date.current
      reconciliation = entity && Accounting::BankReconciliation.new(legal_entity: entity, date: date)

      render inertia: {
        guide: guide_props,
        entities: entities.map do |e|
          { label: e.name, href: finance_bank_reconciliation_path(legal_entity_id: e.id, date: date), current: e == entity }
        end,
        legal_entity_id: entity&.id,
        date: date.iso8601,
        date_label: long_date(date),
        quick_dates: quick_dates(entity, date),
        fiscal_year: reconciliation&.fiscal_year&.label,
        start_label: reconciliation && long_date(reconciliation.start_date),
        rows: reconciliation ? reconciliation.rows.map { |row| row_props(row, reconciliation) } : [],
        url: finance_bank_reconciliation_path
      }
    end

    private

    def set_accounting_shell
      @accounting_view = true
      @page_guide_inline = true
    end

    def guide_props
      page = Finance::Guide.page(controller_path, action_name)
      return nil unless page

      { purpose: page.purpose, steps: page.steps,
        terms: page.terms.map { |key| Finance::Guide.term(key) }.compact.map { |t| { word: t.word, definition: t.definition } } }
    end

    # Les dates qu'on rapproche : la fin de l'exercice en cours et de l'exercice
    # précédent, et aujourd'hui.
    def quick_dates(entity, date)
      return [] unless entity

      ends = entity.fiscal_years.select { |y| y.ends_on <= Date.current.end_of_year }.sort_by(&:ends_on).last(2).map(&:ends_on)
      (ends + [Date.current]).uniq.sort.map do |day|
        { label: day == Date.current ? "Aujourd'hui" : long_date(day),
          href: finance_bank_reconciliation_path(legal_entity_id: entity.id, date: day), current: day == date }
      end
    end

    def row_props(row, reconciliation)
      date = reconciliation.date
      start = reconciliation.start_date
      entity = reconciliation.legal_entity
      {
        account_id: row.general_account.id,
        code: row.general_account.code,
        name: row.general_account.name,
        cash_accounts: row.cash_accounts.map(&:name),
        kind: row.cash_accounts.first.kind,
        anchor: (if row.anchor
                   { date_label: long_date(row.anchor.date), source: row.anchor.source, covered: row.covered?(date) }
                 end),
        bank_cents: row.bank_cents,
        ledger_cents: row.ledger_cents,
        difference_cents: row.difference_cents,
        reconciled: row.reconciled?,
        unposted_cents: row.unposted_cents,
        unposted_count: row.unposted_count,
        unposted_url: (if row.cash_accounts.one?
                         finance_cash_entries_path(cash_account_id: row.cash_accounts.first.id, from: start, to: date)
                       else
                         finance_cash_entries_path(from: start, to: date)
                       end),
        bank_start_cents: row.bank_start_cents,
        bank_start_label: long_date(start - 1),
        opening_cents: row.opening_cents,
        opening_gap_cents: row.opening_gap_cents,
        others: row.others.map do |other|
          { id: other.journal_entry.id, date_label: long_date(other.date), reference: other.reference,
            label: other.label, cents: other.cents, url: other_url(other.journal_entry, row.general_account) }
        end,
        others_cents: row.others_cents,
        mismatch_cents: row.mismatch_cents,
        unexplained_cents: row.unexplained_cents,
        earlier_unposted_count: row.earlier_unposted_count,
        ledger_url: finance_ledger_path(general_account_id: row.general_account.id, legal_entity_id: entity.id, from: start, to: date)
      }
    end

    # Une OD mène à sa fiche ; le reste au grand livre du compte, ce jour-là.
    def other_url(journal_entry, general_account)
      if journal_entry.source_type == "ManualEntry"
        finance_manual_entry_path(journal_entry.source_id)
      else
        finance_ledger_path(general_account_id: general_account.id, legal_entity_id: journal_entry.legal_entity_id,
                            from: journal_entry.entry_date, to: journal_entry.entry_date)
      end
    end

    def long_date(date) = I18n.l(date, format: "%-d %B %Y")

    def parsed_date(raw)
      raw.present? ? Date.parse(raw.to_s) : nil
    rescue Date::Error
      nil
    end
  end
end
