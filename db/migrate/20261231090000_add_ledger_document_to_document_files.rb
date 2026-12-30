# Les anciennes factures du Drive (Michael, 2026-12-30) : rangées dans
# Documents, elles s'ouvrent aussi depuis l'écriture reprise de Winbooks.
class AddLedgerDocumentToDocumentFiles < ActiveRecord::Migration[8.1]
  def change
    add_reference :document_files, :ledger_document, foreign_key: { on_delete: :nullify }
  end
end
