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
# Un projet : quelque chose qu'on veut mettre en place aux 4 Sources, à plusieurs
# (Michael, 2026-12-30). Tâches rangées en groupes, discussions, notes,
# documents, décisions, et « où on en est » en une phrase.
class Project < ApplicationRecord
  # Où en est le projet. Volontairement court : un projet avance, attend ou est
  # fini ; le détail vit dans ses tâches.
  STATUSES = %w[active paused done].freeze
  STATUS_LABELS = {
    "active" => "En cours",
    "paused" => "En pause",
    "done" => "Terminé"
  }.freeze

  # Ceux qui le portent, à égalité. `projects.human_id`, l'ancien porteur
  # unique, n'est plus lu.
  has_many :project_carriers, dependent: :destroy
  has_many :carriers, -> { order(:name) }, through: :project_carriers, source: :human
  # Le pôle qui porte le projet (Michael, 2026-10-19) : sa page liste ses
  # projets et leur avancement. Facultatif en base pour les projets d'avant ;
  # exigé dès qu'on enregistre le projet.
  belongs_to :team, optional: true
  has_many :bundles
  has_many :tasks, through: :bundles
  has_many :points, class_name: "ProjectPoint", dependent: :destroy
  has_one :latest_point, -> { latest_first }, class_name: "ProjectPoint"
  has_many :topics, class_name: "ProjectTopic", dependent: :destroy
  has_many :notes, class_name: "ProjectNote", dependent: :destroy
  has_many :visits, class_name: "ProjectVisit", dependent: :delete_all
  has_many :decisions, dependent: :nullify
  # Son dossier dans la section Documents, né avec le premier document
  # (`Projects::AddDocuments`).
  belongs_to :document_folder, optional: true

  has_paper_trail
  has_soft_deletion default_scope: true

  validates :name,
            presence: true,
            uniqueness: { conditions: -> { where(deleted_at: nil) } }
  validates :team, presence: { message: "doit être choisi : chaque projet appartient à un pôle" }
  validates :status, inclusion: { in: STATUSES }

  def carrier_users = carriers.includes(:user).filter_map(&:user)

  # Là où va une tâche ajoutée sans dire où : le premier groupe.
  def default_bundle
    bundles.order(Arel.sql("bundles.position IS NULL, bundles.position, bundles.id")).first ||
      bundles.create!(name: Bundle::DEFAULT_NAME, position: 0)
  end

  # Depuis quand on attend des nouvelles : le dernier point, sinon sa création.
  def last_news_at = latest_point&.created_at || created_at

  def stale?(now = Time.current) = status == "active" && last_news_at < now - ProjectPoint::STALE_AFTER

  def status_label = STATUS_LABELS.fetch(status, status)
  def done? = status == "done"

  def tasks_canceled
    tasks.where(status: Task::STATUS_CANCELED)
  end

  def tasks_closed
    tasks.where(status: Task::STATUS_CLOSED)
  end

  def tasks_in_progress
    tasks.where(status: Task::STATUS_IN_PROGRESS)
  end

  def tasks_open
    tasks.where(status: Task::STATUS_OPEN)
  end
end
