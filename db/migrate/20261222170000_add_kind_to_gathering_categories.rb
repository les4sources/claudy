# La nature d'une catégorie de l'agenda des Sourciers (Michael, 2026-12-22) :
# un vrai rassemblement, qui est là ou pas (vacances, gardes), ou le calendrier
# scolaire. Reprise d'après le nom, à corriger ensuite sur la fiche.
class AddKindToGatheringCategories < ActiveRecord::Migration[8.1]
  def up
    add_column :gathering_categories, :kind, :string, null: false, default: "gathering"
    execute "UPDATE gathering_categories SET kind = 'absence' WHERE name ~* '(vacances|absence|garde)'"
    execute "UPDATE gathering_categories SET kind = 'holiday' WHERE name ~* '(scolaire|férié)'"
  end

  def down
    remove_column :gathering_categories, :kind
  end
end
