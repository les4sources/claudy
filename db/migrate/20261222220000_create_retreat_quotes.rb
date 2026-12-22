# Devis des mises au vert (Michael, 2026-12-22), enregistrés depuis la dernière
# étape du formulaire public. `document` est ce que dit le PDF, figé.
class CreateRetreatQuotes < ActiveRecord::Migration[8.1]
  def change
    create_table :retreat_quotes do |t|
      t.string :number, null: false, index: { unique: true }
      t.string :token, null: false, index: { unique: true }
      t.date :issued_on, null: false
      t.date :valid_until, null: false
      t.string :organization, null: false
      t.string :email, null: false
      t.jsonb :choices, null: false, default: {}
      t.jsonb :document, null: false, default: {}
      t.references :stay, foreign_key: { on_delete: :nullify }
      t.timestamps
    end
  end
end
