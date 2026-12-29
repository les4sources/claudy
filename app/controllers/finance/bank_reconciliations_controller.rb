module Finance
  # Comptabilité › Banque › Rapprochement bancaire (Michael, 2026-12-22, pour
  # clôturer 2026) : par structure et à une date, le solde de chaque compte de
  # banque et de caisse selon le relevé, contre le grand livre, et de quoi
  # l'écart est fait. Lecture seule ; le calcul vit dans
  # `Accounting::BankReconciliation`. Écran React
  # (`app/frontend/pages/finance/bank_reconciliations/show.tsx`).
  class BankReconciliationsController < InertiaController
    include AccountingReactScreen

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
            label: other.label, cents: other.cents, url: other_url(other.journal_entry) }
        end,
        others_cents: row.others_cents,
        mismatch_cents: row.mismatch_cents,
        unexplained_cents: row.unexplained_cents,
        details: row_details(row, reconciliation),
        earlier_unposted_count: row.earlier_unposted_count,
        ledger_url: finance_ledger_path(general_account_id: row.general_account.id, legal_entity_id: entity.id, from: start, to: date)
      }
    end

    # Ce qu'on ouvre derrière chaque montant ; les écarts se bâtissent à
    # l'écran, de ces parts-ci.
    def row_details(row, reconciliation)
      date = reconciliation.date
      start = reconciliation.start_date
      period = { du: start.iso8601, au: date.iso8601 }
      account = { comptes: row.general_account.id, structures: reconciliation.legal_entity.id }
      cash = row.cash_accounts.map(&:id)
      opening = Accounting::Balances.opening?(reconciliation.fiscal_year) ? { colonne: "mouvement", journaux: "opening", vivantes: "1" } : { colonne: "report" }
      {
        bank: row.points.map { |point| Bookkeeping::Details.part(point.cash_account.name, point.cents, detail: point_detail(point, date)) },
        ledger: amount_detail("ecritures", **account, **period, colonne: "solde"),
        year_lines: amount_detail("tresorerie", comptes: cash, **period),
        unposted: amount_detail("tresorerie", comptes: cash, non_passees: "1", **period),
        opening: amount_detail("ecritures", **account, **period, **opening),
        mismatches: row.mismatches.map { |entry, cents| Bookkeeping::Details.part(entry.counterparty_name.presence || entry.label, cents, date_label: long_date(entry.entry_date), url: finance_cash_entry_path(entry)) }
      }
    end

    # Le relevé (ou le comptage), et les lignes entre lui et la date.
    def point_detail(point, date)
      anchor = point.anchor
      later = anchor.date > date
      lines = amount_detail("tresorerie", comptes: point.cash_account.id, inverse: ("1" if later),
                                          du: ((later ? date : anchor.date) + 1).iso8601, au: (later ? anchor.date : date).iso8601)
      between = point.cents - anchor.balance_cents
      Bookkeeping::Details.parts(point.cash_account.name, [
        Bookkeeping::Details.part("#{anchor.source.upcase_first} du #{long_date(anchor.date)}", anchor.balance_cents),
        (Bookkeeping::Details.part(later ? "Lignes arrivées après le #{long_date(date)}, à retrancher" : "Lignes arrivées depuis", between, detail: lines) unless between.zero?)
      ])
    end

    # La fiche de l'écriture ; pour une OD, la sienne.
    def other_url(entry)
      entry.source_type == "ManualEntry" ? finance_manual_entry_path(entry.source_id) : finance_journal_entry_path(entry)
    end

    def parsed_date(raw)
      raw.present? ? Date.parse(raw.to_s) : nil
    rescue Date::Error
      nil
    end
  end
end
