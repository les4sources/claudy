# Un relevé de porteur dont les prestations sont déjà comprises dans une facture
# reçue (Michael, 2026-12-29) : la facture porte la charge et la dette.
class AddPurchaseInvoiceToCarrierStatements < ActiveRecord::Migration[8.1]
  def change
    add_reference :carrier_statements, :purchase_invoice, foreign_key: true, null: true
  end
end
