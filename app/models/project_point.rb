# « Où on en est » : une ou deux phrases écrites par quelqu'un du projet. La
# dernière s'affiche sous le titre ; les autres restent dans le fil.
# == Schema Information
#
# Table name: project_points
#
#  id         :bigint           not null, primary key
#  body       :text             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  author_id  :bigint
#  project_id :bigint           not null
#
# Indexes
#
#  index_project_points_on_author_id                  (author_id)
#  index_project_points_on_project_id_and_created_at  (project_id,created_at)
#
# Foreign Keys
#
#  fk_rails_...  (author_id => users.id) ON DELETE => nullify
#  fk_rails_...  (project_id => projects.id)
#
class ProjectPoint < ApplicationRecord
  # Au-delà, le projet est « sans nouvelles » : la liste le dit et la cloche de
  # ses porteurs aussi (`Projects::Nudge`).
  STALE_AFTER = 21.days

  belongs_to :project
  belongs_to :author, class_name: "User", optional: true

  normalizes :body, with: ->(text) { text.to_s.strip }
  validates :body, presence: { message: "Écris où on en est, en une phrase ou deux." }

  scope :latest_first, -> { order(created_at: :desc, id: :desc) }
end
