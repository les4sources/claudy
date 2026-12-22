module Finance
  # La FICHE d'une écriture (Michael, 2026-12-22) : ses lignes, la pièce d'où
  # elle vient, ce qui l'a contre-passée, ce qui la lettre. Lecture seule : une
  # écriture ne se corrige pas ici mais depuis sa pièce d'origine. Écran React
  # (`app/frontend/pages/finance/journal_entries/show.tsx`).
  class JournalEntriesController < InertiaController
    include AccountingReactScreen

    def show
      entry = JournalEntry.includes(:fiscal_year, :legal_entity, :source, :reversal, :reversal_of,
                                    journal_lines: %i[general_account analytic_account third_party team lettering]).find(params[:id])
      book = Accounting::JournalBook.new(entry.fiscal_year)
      journal = book.journal_of(entry)
      origin = Accounting::EntryOrigin.new(entry)
      previous, following = book.neighbours(entry)

      render inertia: {
        guide: guide_props,
        entry: {
          reference: entry.reference,
          label: entry.label,
          entity: entry.legal_entity.name,
          journal: journal&.label || entry.journal_label,
          date_label: long_date(entry.entry_date),
          fiscal_year: entry.fiscal_year.label,
          locked: entry.locked?,
          posted_label: I18n.l(entry.posted_at, format: "%-d %B %Y à %Hh%M"),
          author: entry.whodunnit,
          total_cents: entry.debit_cents,
          origin: { label: origin.label, url: origin.path },
          reversal: link_props(entry.reversal),
          reversal_of: link_props(entry.reversal_of),
          lines: entry.journal_lines.sort_by(&:id).map { |line| line_props(line, entry) }
        },
        journal_url: finance_journal_path(journal&.key || entry.journal, fiscal_year_id: entry.fiscal_year_id),
        journals_url: finance_journals_path(fiscal_year_id: entry.fiscal_year_id),
        previous_url: (finance_journal_entry_path(previous) if previous),
        next_url: (finance_journal_entry_path(following) if following)
      }
    end

    private

    def line_props(line, entry)
      year = entry.fiscal_year
      {
        id: line.id,
        account_code: line.general_account.code,
        account_name: line.general_account.name,
        ledger_url: finance_ledger_path(general_account_id: line.general_account_id, legal_entity_id: entry.legal_entity_id,
                                        from: year.starts_on, to: year.ends_on),
        label: (line.label if line.label != entry.label),
        third_party: line.third_party&.name,
        team: line.team&.name,
        analytic: line.analytic_account&.name,
        lettering: line.lettering&.code,
        debit_cents: line.debit_cents,
        credit_cents: line.credit_cents
      }
    end

    def link_props(entry)
      entry && { reference: entry.reference, date_label: long_date(entry.entry_date), url: finance_journal_entry_path(entry) }
    end
  end
end
