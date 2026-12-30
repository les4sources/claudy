# Une note d'un projet : tout le collectif la lit et la corrige.
#
# Le texte est un `rich_text` (images comprises), que PaperTrail ne suit pas :
# `body_html` en garde la copie, et c'est elle qui porte l'historique et permet
# de remettre une ancienne version.
# == Schema Information
#
# Table name: project_notes
#
#  id         :bigint           not null, primary key
#  body_html  :text
#  deleted_at :datetime
#  title      :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  author_id  :bigint
#  editor_id  :bigint
#  project_id :bigint           not null
#
# Indexes
#
#  index_project_notes_on_author_id   (author_id)
#  index_project_notes_on_editor_id   (editor_id)
#  index_project_notes_on_project_id  (project_id)
#
# Foreign Keys
#
#  fk_rails_...  (author_id => users.id) ON DELETE => nullify
#  fk_rails_...  (editor_id => users.id) ON DELETE => nullify
#  fk_rails_...  (project_id => projects.id)
#
class ProjectNote < ApplicationRecord
  PURPOSE_TITLE = "Pourquoi ce projet".freeze

  belongs_to :project
  belongs_to :author, class_name: "User", optional: true
  belongs_to :editor, class_name: "User", optional: true

  has_rich_text :body

  before_save { self.body_html = body.body&.to_html.to_s }

  has_paper_trail
  has_soft_deletion default_scope: true

  normalizes :title, with: ->(text) { text.to_s.squish }
  validates :title, presence: { message: "Donne un titre à la note." }, length: { maximum: 200 }

  # Les textes d'avant, le plus récent d'abord : [version, titre, html].
  Former = Struct.new(:id, :title, :html, :at, :user_id, keyword_init: true)

  # Chaque version garde l'état d'AVANT la modification ; qui l'a écrit et quand
  # se lisent donc sur cet état (`editor_id`, `updated_at`).
  def former_versions
    versions.where(event: "update").reorder(id: :desc).filter_map do |version|
      next unless version.changeset.key?("body_html")

      past = version.reify(dup: true)
      next if past.nil? || past.body_html.blank?

      Former.new(id: version.id, title: past.title, html: past.body_html, at: past.updated_at, user_id: past.editor_id)
    end
  end
end
