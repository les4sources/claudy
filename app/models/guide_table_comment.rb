# Un commentaire sur une ligne d'un tableau du Guide (la fiche de la ligne).
class GuideTableComment < ApplicationRecord
  belongs_to :row, class_name: "GuideTableRow", foreign_key: :guide_table_row_id, inverse_of: :comments
  belongs_to :user, optional: true

  validates :body, presence: true, length: { maximum: 5000 }
end
