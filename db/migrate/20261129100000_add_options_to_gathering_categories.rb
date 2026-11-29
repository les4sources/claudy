# Chaque type de rassemblement choisit ce que sa page propose (Michael,
# 2026-11-29) : un conseil a son ordre du jour en quatre temps, un chantier
# ses actions, d'autres moments seulement un espace de notes. Tout est activé
# par défaut, pour toutes les catégories existantes : la colonne naît à true.
class AddOptionsToGatheringCategories < ActiveRecord::Migration[8.1]
  def change
    add_column :gathering_categories, :agenda_enabled, :boolean, default: true, null: false
    add_column :gathering_categories, :actions_enabled, :boolean, default: true, null: false
    add_column :gathering_categories, :notes_enabled, :boolean, default: true, null: false
    add_column :gathering_categories, :report_enabled, :boolean, default: true, null: false
  end
end
