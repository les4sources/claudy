# == Schema Information
#
# Table name: projects
#
#  id                 :bigint           not null, primary key
#  deleted_at         :datetime
#  description        :text
#  due_date           :date
#  last_nudged_on     :date
#  name               :string
#  status             :string           default("active"), not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  document_folder_id :bigint
#  human_id           :bigint
#  team_id            :bigint
#
# Indexes
#
#  index_projects_on_document_folder_id  (document_folder_id)
#  index_projects_on_human_id            (human_id)
#  index_projects_on_team_id             (team_id)
#
# Foreign Keys
#
#  fk_rails_...  (document_folder_id => document_folders.id) ON DELETE => nullify
#  fk_rails_...  (human_id => humans.id)
#  fk_rails_...  (team_id => teams.id)
#
require 'rails_helper'

RSpec.describe Project, type: :model do
  pending "add some examples to (or delete) #{__FILE__}"
end
