# Le passage d'une personne sur un projet : ce qui est arrivé depuis sa visite
# d'avant (`previous_seen_at`), et ce qu'elle a déjà ouvert (`reads`, une heure
# par discussion ou note).
#
# Une visite dure tant qu'on y revient dans la demi-heure : cliquer d'un onglet
# à l'autre n'efface pas ce qui était nouveau en arrivant.
# == Schema Information
#
# Table name: project_visits
#
#  id               :bigint           not null, primary key
#  last_seen_at     :datetime         not null
#  previous_seen_at :datetime
#  reads            :jsonb            not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  project_id       :bigint           not null
#  user_id          :bigint           not null
#
# Indexes
#
#  index_project_visits_on_project_id_and_user_id  (project_id,user_id) UNIQUE
#  index_project_visits_on_user_id                 (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (project_id => projects.id)
#  fk_rails_...  (user_id => users.id) ON DELETE => cascade
#
class ProjectVisit < ApplicationRecord
  SAME_VISIT = 30.minutes

  belongs_to :project
  belongs_to :user

  def self.record!(project:, user:, now: Time.current)
    visit = create_or_find_by!(project: project, user: user) { |fresh| fresh.last_seen_at = now }
    visit.previous_seen_at = visit.last_seen_at if visit.last_seen_at < now - SAME_VISIT
    visit.update!(last_seen_at: now) unless visit.last_seen_at == now
    visit
  end

  # Jusqu'où cette personne a lu : l'ouverture de la chose, sinon son premier
  # passage sur le projet (ce qui était déjà là n'est pas « nouveau »).
  def read_until(record)
    at = reads[key(record)]
    at ? Time.zone.parse(at) : created_at
  end

  def read!(record, now: Time.current)
    update!(reads: reads.merge(key(record) => now.iso8601(6)))
  end

  private

  def key(record) = "#{record.class.name}-#{record.id}"
end
