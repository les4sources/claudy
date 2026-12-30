module Finance
  # La FICHE d'une écriture (Michael, 2026-12-22) : ses lignes, la pièce d'où
  # elle vient, ce qui l'a contre-passée, ce qui la lettre. Écran React
  # (`app/frontend/pages/finance/journal_entries/show.tsx`) ; le grand livre
  # ouvre la même fiche en fenêtre (`Bookkeeping::JournalEntryProps`).
  class JournalEntriesController < InertiaController
    include AccountingReactScreen
    open_to_entity_readers :show

    def show
      entry = JournalEntry.includes(*Bookkeeping::JournalEntryProps::INCLUDES).find(params[:id])
      previous, following = Accounting::JournalBook.new(entry.fiscal_year).neighbours(entry)

      render inertia: {
        guide: guide_props,
        entry: Bookkeeping::JournalEntryProps.new(view: helpers).sheet(entry),
        journals_url: finance_journals_path(fiscal_year_id: entry.fiscal_year_id),
        previous_url: (finance_journal_entry_path(previous) if previous),
        next_url: (finance_journal_entry_path(following) if following)
      }
    end
  end
end
