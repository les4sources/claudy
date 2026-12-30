# Les comptes approuvés d'un exercice, tels que le conseil les a arrêtés, à
# côté du grand livre (Michael, 2026-12-30) : 2022 à 2024 ont été repris de
# Winbooks sans leurs écritures de fin d'année, et ne se réécrivent plus.
class CreateApprovedStatements < ActiveRecord::Migration[8.1]
  def change
    create_table :approved_statements do |t|
      t.references :fiscal_year, null: false, foreign_key: true, index: false
      t.string :source, null: false
      t.date :approved_on
      t.text :note
      t.datetime :deleted_at
      t.timestamps
      t.index :fiscal_year_id, unique: true, where: "deleted_at IS NULL", name: "index_approved_statements_one_per_year"
    end

    create_table :approved_balances do |t|
      t.references :approved_statement, null: false, foreign_key: true, index: false
      t.references :general_account, null: false, foreign_key: true
      t.bigint :balance_cents, null: false
      t.timestamps
      t.index %i[approved_statement_id general_account_id], unique: true, name: "index_approved_balances_one_per_account"
    end
  end
end
