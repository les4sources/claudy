# Sections du Guide en brouillon (Michael, 2026-12-29). Tout ce qui existe reste
# publié : rien ne change le jour du déploiement.
class AddDraftToGuideChapters < ActiveRecord::Migration[8.1]
  def change
    add_column :guide_chapters, :draft, :boolean, default: false, null: false
  end
end
