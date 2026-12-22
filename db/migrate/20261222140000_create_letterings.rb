# Le lettrage des comptes de tiers (Michael, 2026-12-22, clôture 2026) : des
# lignes 40 / 44 d'un même tiers dont le total fait zéro, pointées ensemble
# (la facture et son paiement). Une ligne lettrée sort des « postes ouverts ».
class CreateLetterings < ActiveRecord::Migration[8.1]
  def change
    create_table :letterings do |t|
      t.references :legal_entity, null: false, foreign_key: true
      t.references :general_account, null: false, foreign_key: true
      t.references :third_party, null: false, foreign_key: true
      t.references :user, foreign_key: true
      t.string :code, null: false
      t.timestamps
    end
    add_index :letterings, %i[legal_entity_id general_account_id code], unique: true

    add_reference :journal_lines, :lettering, foreign_key: true
  end
end
