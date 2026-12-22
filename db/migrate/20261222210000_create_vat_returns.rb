# La TVA des structures assujetties (Michael, 2026-12-22, clôture 2026) : les
# déclarations trimestrielles déposées, le régime donné à la main à une pièce
# que le grand livre ne suffit pas à classer, et les clients exemptés (art. 44)
# que le listing annuel ne reprend pas.
class CreateVatReturns < ActiveRecord::Migration[8.1]
  def change
    create_table :vat_returns do |t|
      t.references :legal_entity, null: false, foreign_key: true
      t.references :user, foreign_key: true
      t.date :period_start, null: false
      t.date :period_end, null: false
      t.date :filed_on, null: false
      t.bigint :declared_cents, null: false
      t.jsonb :grids, null: false, default: {}
      t.bigint :journal_entry_ids, array: true, null: false, default: []
      t.timestamps
    end
    add_index :vat_returns, %i[legal_entity_id period_start], unique: true

    create_table :vat_treatments do |t|
      t.references :journal_entry, null: false, foreign_key: true, index: { unique: true }
      t.references :user, foreign_key: true
      t.string :treatment, null: false
      t.timestamps
    end

    add_column :third_parties, :vat_exempt, :boolean, null: false, default: false
  end
end
