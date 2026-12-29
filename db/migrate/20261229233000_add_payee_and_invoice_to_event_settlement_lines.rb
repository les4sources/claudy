# La part d'un organisateur payé via une société, comme ses activités (Michael,
# 2026-12-29) : le tiers est figé au règlement, et la facture de ce tiers peut
# porter la charge et la dette à la place de la part.
class AddPayeeAndInvoiceToEventSettlementLines < ActiveRecord::Migration[8.1]
  def change
    add_reference :event_settlement_lines, :third_party, foreign_key: true, null: true
    add_reference :event_settlement_lines, :purchase_invoice, foreign_key: true, null: true
  end
end
