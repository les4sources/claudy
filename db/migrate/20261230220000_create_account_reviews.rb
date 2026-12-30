# La revue de l'année (Michael, 2026-12-30, demande de Gaëlle) : un compte relu
# ligne par ligne et jugé bon pour un exercice. `line_ids` garde les lignes
# qu'on avait sous les yeux : ce qui arrive sur le compte ensuite se voit.
class CreateAccountReviews < ActiveRecord::Migration[8.1]
  def change
    create_table :account_reviews do |t|
      t.references :fiscal_year, null: false, foreign_key: true, index: false
      t.references :general_account, null: false, foreign_key: true
      t.references :user, foreign_key: true
      t.bigint :line_ids, array: true, null: false, default: []
      t.timestamps
      t.index %i[fiscal_year_id general_account_id], unique: true
    end
  end
end
