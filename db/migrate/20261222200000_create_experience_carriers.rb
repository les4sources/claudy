# Une activité portée à plusieurs (Michael, 2026-12-22). `experiences.human_id`
# reste le porteur quand il n'y en a qu'un ; il est vide quand ils sont plusieurs
# (voir `Experience#carrier_human_ids=`).
class CreateExperienceCarriers < ActiveRecord::Migration[8.1]
  def up
    create_table :experience_carriers do |t|
      t.references :experience, null: false, foreign_key: true, index: false
      t.references :human, null: false, foreign_key: true
      t.timestamps
      t.index [:experience_id, :human_id], unique: true
    end

    execute <<~SQL.squish
      INSERT INTO experience_carriers (experience_id, human_id, created_at, updated_at)
      SELECT id, human_id, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM experiences WHERE human_id IS NOT NULL
    SQL
  end

  def down
    drop_table :experience_carriers
  end
end
