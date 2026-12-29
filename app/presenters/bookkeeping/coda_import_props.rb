module Bookkeeping
  # Le dépôt des relevés bancaires (CODA, export Excel de Beobank) et la fiche
  # d'un fichier importé, relevé par relevé.
  class CodaImportProps < BaseProps
    def index
      {
        imports: CodaImport.ordered.map { |import| row(import) },
        # Seuls les comptes en banque reçoivent un relevé : une caisse ou un
        # compte Stripe sans IBAN est normal.
        accounts_without_iban: CashAccount.actives.ordered.select { |account| account.bank? && account.iban.blank? }
                                          .map { |account| { id: account.id, name: account.name, url: view.edit_finance_cash_account_path(account) } },
        urls: { create: view.finance_coda_imports_path }
      }
    end

    def show(import)
      {
        file: row(import).merge(report: import.report.presence),
        statements: import.coda_statements.includes(:cash_account).ordered.map { |statement| statement_row(statement) },
        urls: { index: view.finance_coda_imports_path, unallocated: view.finance_unallocated_cash_entries_path }
      }
    end

    private

    def row(import)
      { id: import.id, filename: import.filename, created_on: long_date(import.creation_date), statements_count: import.statements_count,
        entries_count: import.entries_count, status: { kind: import.imported? ? "ok" : "off", label: import.status_label },
        url: view.finance_coda_import_path(import) }
    end

    def statement_row(statement)
      { id: statement.id, account: statement.cash_account.name, label: statement.label, date: long_date(statement.new_balance_date),
        old_balance_cents: statement.old_balance_cents, new_balance_cents: statement.new_balance_cents, detail: detail("tresorerie", releve: statement.id),
        entries_count: statement.entries_count }
    end
  end
end
