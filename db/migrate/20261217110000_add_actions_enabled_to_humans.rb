# Une personne peut être retirée des listes « Qui » des actions de
# rassemblement (Michael 2026-12-17 : les enfants, les jeunes en volontariat).
class AddActionsEnabledToHumans < ActiveRecord::Migration[8.1]
  def change
    add_column :humans, :actions_enabled, :boolean, default: true, null: false
  end
end
