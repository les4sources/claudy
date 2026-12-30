# Qui porte un projet : une ou plusieurs personnes, à égalité (Michael, 2026-12-30).
# == Schema Information
#
# Table name: project_carriers
#
#  id         :bigint           not null, primary key
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  human_id   :bigint           not null
#  project_id :bigint           not null
#
# Indexes
#
#  index_project_carriers_on_human_id                 (human_id)
#  index_project_carriers_on_project_id_and_human_id  (project_id,human_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (human_id => humans.id)
#  fk_rails_...  (project_id => projects.id)
#
class ProjectCarrier < ApplicationRecord
  belongs_to :project
  belongs_to :human

  has_paper_trail

  validates :human_id, uniqueness: { scope: :project_id }
end
