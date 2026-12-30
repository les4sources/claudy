# Une discussion d'un projet : un sujet et ses messages (`Comment`). Elle peut
# porter sur une tâche, donner lieu à des décisions, et passer à l'ordre du jour
# d'un rassemblement (`agenda_item`).
# == Schema Information
#
# Table name: project_topics
#
#  id             :bigint           not null, primary key
#  deleted_at     :datetime
#  title          :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  agenda_item_id :bigint
#  author_id      :bigint
#  project_id     :bigint           not null
#  task_id        :bigint
#
# Indexes
#
#  index_project_topics_on_agenda_item_id  (agenda_item_id)
#  index_project_topics_on_author_id       (author_id)
#  index_project_topics_on_project_id      (project_id)
#  index_project_topics_on_task_id         (task_id)
#
# Foreign Keys
#
#  fk_rails_...  (agenda_item_id => agenda_items.id) ON DELETE => nullify
#  fk_rails_...  (author_id => users.id) ON DELETE => nullify
#  fk_rails_...  (project_id => projects.id)
#  fk_rails_...  (task_id => tasks.id) ON DELETE => nullify
#
class ProjectTopic < ApplicationRecord
  include Commentable

  belongs_to :project
  belongs_to :author, class_name: "User", optional: true
  belongs_to :task, optional: true
  belongs_to :agenda_item, optional: true
  has_many :decisions, dependent: :nullify

  has_paper_trail
  has_soft_deletion default_scope: true

  normalizes :title, with: ->(text) { text.to_s.squish }
  validates :title, presence: { message: "Dis de quoi tu veux parler." }, length: { maximum: 200 }

  # Ceux qui portent le projet, qui a lancé la discussion, et à qui la tâche est
  # confiée ; `CommentPosted` ajoute ceux qui ont déjà écrit.
  def comment_recipients = (project.carrier_users + [author] + task&.humans.to_a.map(&:user)).compact.uniq
  def comment_label = "la discussion « #{title} »"

  def comment_path
    Rails.application.routes.url_helpers.project_path(project_id, vue: "discussions", sujet: id)
  end
end
