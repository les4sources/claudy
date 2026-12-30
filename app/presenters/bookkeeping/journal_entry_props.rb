module Bookkeeping
  # Une écriture lue en entier : sa page, et la fenêtre du grand livre.
  class JournalEntryProps < BaseProps
    INCLUDES = [:fiscal_year, :legal_entity, :source, :reversal, :reversal_of,
                { journal_lines: %i[general_account analytic_account third_party team lettering] }].freeze

    def sheet(entry)
      journal = Accounting::JournalBook.new(entry.fiscal_year).journal_of(entry)

      {
        id: entry.id,
        url: view.finance_journal_entry_path(entry),
        reference: entry.reference,
        label: entry.label,
        entity: entry.legal_entity.name,
        journal: journal&.label || entry.journal_label,
        journal_url: view.finance_journal_path(journal&.key || entry.journal, fiscal_year_id: entry.fiscal_year_id),
        date_label: long_date(entry.entry_date),
        fiscal_year: entry.fiscal_year.label,
        locked: entry.locked?,
        posted_label: I18n.l(entry.posted_at, format: "%-d %B %Y à %Hh%M"),
        author: (entry.whodunnit unless view.entity_reading?),
        total_cents: entry.debit_cents,
        origin: origin_props(entry),
        documents: documents(entry),
        reversal: link(entry.reversal),
        reversal_of: link(entry.reversal_of),
        lines: entry.journal_lines.sort_by(&:id).map { |line| line_props(line, entry) }
      }
    end

    private

    # La facture d'avant Claudy, copiée du Drive dans Documents. Qui n'ouvre pas
    # Documents ne la voit pas : l'adresse lui serait refusée.
    def documents(entry)
      return [] unless entry.source.is_a?(LedgerDocument) && view.section_readable?(:documents)

      entry.source.document_files.kept.includes(file_attachment: :blob).order(:name).map do |file|
        {
          id: file.id, name: file.name, url: view.documents_file_path(file),
          viewer: (file.kind.to_s if file.inline?),
          raw_url: (view.raw_documents_file_path(file, filename: file.name) if file.inline?)
        }
      end
    end

    # Une pièce dont l'écran est fermé au lecteur se dit par sa seule nature :
    # son libellé peut nommer un compte ou une personne d'une autre structure.
    def origin_props(entry)
      origin = Accounting::EntryOrigin.new(entry)
      url = view.entity_open_path(origin.path)
      { label: url || !view.entity_reading? ? origin.label : origin.kind_label, url: url }
    end

    def line_props(line, entry)
      year = entry.fiscal_year
      {
        id: line.id,
        account_code: line.general_account.code,
        account_name: line.general_account.name,
        ledger_url: view.finance_ledger_path(general_account_id: line.general_account_id, legal_entity_id: entry.legal_entity_id,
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

    def link(entry)
      entry && { id: entry.id, reference: entry.reference, date_label: long_date(entry.entry_date), url: view.finance_journal_entry_path(entry) }
    end
  end
end
