# == Schema Information
#
# Table name: gatherings
#
#  id                    :bigint           not null, primary key
#  deleted_at            :datetime
#  ends_at               :datetime         not null
#  location              :string
#  name                  :string
#  starts_at             :datetime         not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  gathering_category_id :bigint           not null
#
# Indexes
#
#  index_gatherings_on_gathering_category_id  (gathering_category_id)
#  index_gatherings_on_starts_at_and_ends_at  (starts_at,ends_at)
#
# Foreign Keys
#
#  fk_rails_...  (gathering_category_id => gathering_categories.id)
#
class Gathering < ApplicationRecord
  include Commentable

  include PublicActivity::Model
  tracked owner: Proc.new { |controller, _model| controller.current_user rescue nil }

  # Un type supprimé quitte les choix, pas les rassemblements qui le portent.
  belongs_to :gathering_category, -> { unscope(where: :deleted_at) }
  has_many :agenda_items, -> { ordered }, dependent: :destroy
  has_many :gathering_actions, -> { ordered }, dependent: :destroy
  has_many :decisions, dependent: :nullify
  has_many :agenda_item_notes, dependent: :destroy
  # Les pôles concernés (epic #239, phase 2). Aucun pôle = rassemblement
  # transversal : la réunion du collectif entier n'appartient à personne.
  has_many :gathering_teams, dependent: :destroy
  has_many :teams, through: :gathering_teams

  has_paper_trail
  has_soft_deletion default_scope: true

  has_rich_text :notes
  has_rich_text :report

  attr_accessor :starts_at_date, :starts_at_time, :ends_at_date, :ends_at_time

  validates :starts_at, :ends_at, presence: true
  validate  :ends_after_starts

  by_star_field :starts_at, :ends_at

  scope :upcoming, -> { where("ends_at >= ?", Time.current).order(:starts_at) }
  # Le complément d'upcoming : ce qui est terminé, le plus récent d'abord.
  scope :past, -> { where("ends_at < ?", Time.current).order(starts_at: :desc) }
  # Les vrais rassemblements, sans les absences ni le calendrier scolaire que
  # l'agenda porte aussi (`GatheringCategory::KINDS`).
  scope :meetings, -> { where.not(gathering_category_id: GatheringCategory.unscoped.where.not(kind: "gathering").select(:id)) }
  scope :for_team, ->(team_id) { joins(:gathering_teams).where(gathering_teams: { team_id: team_id }) }

  def transversal? = teams.empty?

  # La page montre-t-elle cette section ? Oui si le type de rassemblement
  # l'active, ou si le rassemblement y a déjà du contenu : couper une option
  # ne cache jamais ce qui a été écrit. Les décisions prises suivent l'ordre
  # du jour en quatre temps. Sans type choisi, tout reste visible.
  def shows?(option)
    return true if gathering_category.nil?
    return true if gathering_category.option_enabled?(option == :decisions ? :agenda : option)

    case option
    when :agenda then agenda_items.exists? || agenda_item_notes.exists?
    when :decisions then decisions.exists?
    when :actions then gathering_actions.exists?
    when :notes then notes.to_plain_text.present?
    when :report then report.to_plain_text.present?
    else raise ArgumentError, "option inconnue : #{option}"
    end
  end

  # Nom de l'objet dans le titre d'une notification de commentaire (epic #242,
  # phase 2) : « … a commenté le rassemblement du 3 mars ».
  def comment_label
    return "le rassemblement" if starts_at.blank?

    "le rassemblement du #{I18n.l(starts_at.to_date, format: :long)}"
  end

  private

  def ends_after_starts
    return if starts_at.blank? || ends_at.blank?
    errors.add(:ends_at, "doit être après le début") if ends_at < starts_at
  end
end
