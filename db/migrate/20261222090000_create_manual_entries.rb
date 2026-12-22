# Les opérations diverses tapées à la main (Michael, 2026-12-22) : ce que le
# comptable passait dans Winbooks à la clôture (régularisations, extournes,
# reclassements, provisions). La pièce d'une écriture du journal « Opérations
# diverses » : qui l'a passée, pourquoi, et l'écriture qu'elle extourne.
class CreateManualEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :manual_entries do |t|
      t.references :legal_entity, null: false, foreign_key: true
      t.references :user, foreign_key: true
      t.date :entry_date, null: false
      t.string :label, null: false
      t.text :reason, null: false
      # L'écriture qu'elle extourne : une seule extourne par écriture.
      t.references :extourne_of, foreign_key: { to_table: :journal_entries }, index: false
      t.timestamps
    end
    add_index :manual_entries, :extourne_of_id, unique: true, where: "extourne_of_id IS NOT NULL"
  end
end
