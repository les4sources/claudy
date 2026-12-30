# La page d'un événement sur les4sources.be se crée désormais sur le site
# (Michael, 2026-12-30) : Claudy ne la publie plus, il en garde l'adresse pour
# en remonter les visites. Les événements déjà publiés depuis Claudy reprennent
# l'adresse qu'ils avaient.
class AddWebPageUrlToEvents < ActiveRecord::Migration[8.1]
  def up
    add_column :events, :web_page_url, :string
    execute <<~SQL.squish
      UPDATE events SET web_page_url = 'https://www.les4sources.be/evenements/' || slug
      WHERE published_at IS NOT NULL AND slug IS NOT NULL
    SQL
  end

  def down
    remove_column :events, :web_page_url
  end
end
