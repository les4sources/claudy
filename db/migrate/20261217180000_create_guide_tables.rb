# Des tableaux dans les sections du Guide (Michael 2026-12-17), pour remplacer
# les fichiers Excel du collectif : un titre, une description, des colonnes
# typées (jsonb) et des lignes dont les valeurs sont rangées par colonne.
class CreateGuideTables < ActiveRecord::Migration[8.1]
  def change
    create_table :guide_tables do |t|
      t.references :guide_chapter, null: false, foreign_key: true
      t.string :title, null: false
      t.text :description
      t.jsonb :columns, null: false, default: []
      t.integer :frozen_columns, null: false, default: 0
      t.integer :position, null: false, default: 0
      t.references :created_by, foreign_key: { to_table: :users }
      t.references :last_editor, foreign_key: { to_table: :users }
      t.datetime :deleted_at
      t.timestamps
    end
    add_index :guide_tables, :deleted_at

    create_table :guide_table_rows do |t|
      t.references :guide_table, null: false, foreign_key: true
      t.jsonb :values, null: false, default: {}
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :guide_table_rows, %i[guide_table_id position]

    create_table :guide_table_comments do |t|
      t.references :guide_table_row, null: false, foreign_key: true
      t.references :user, foreign_key: true
      t.text :body, null: false
      t.timestamps
    end
  end
end
