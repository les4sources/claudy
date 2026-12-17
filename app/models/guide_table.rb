# Un tableau dans une section du Guide (Michael 2026-12-17) : il remplace un
# fichier Excel du collectif (« Transmission Mag et Seb »…). Un titre, une
# description, des colonnes typées et des lignes ; les valeurs d'une ligne sont
# rangées par identifiant de colonne, pour qu'un renommage ou un déplacement de
# colonne ne touche aucune ligne.
#
# `columns` : [{ "id", "name", "type", "options" => [{ "label", "tint" }], "width" }]
# `frozen_columns` : combien de colonnes restent visibles à gauche au défilement.
#
# Il se lit avec sa section (`GuideChapter.readable_by`) et s'écrit comme le
# reste du Guide (Sourciers).
class GuideTable < ApplicationRecord
  TYPES = %w[text long select person phone email money link folder].freeze
  TINTS = %w[blue green yellow red orange grey].freeze
  DEFAULT_WIDTHS = {
    "text" => 170, "long" => 300, "select" => 170, "person" => 160, "phone" => 150,
    "email" => 210, "money" => 120, "link" => 200, "folder" => 200
  }.freeze
  MAX_COLUMNS = 60
  MAX_ROWS = 5000

  has_paper_trail
  has_soft_deletion default_scope: true

  belongs_to :chapter, class_name: "GuideChapter", foreign_key: :guide_chapter_id, inverse_of: :tables
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :last_editor, class_name: "User", optional: true
  has_many :rows, -> { order(:position, :id) }, class_name: "GuideTableRow", inverse_of: :table,
                                                dependent: :destroy

  validates :title, presence: true, length: { maximum: 120 }
  validate :columns_are_valid

  before_validation :normalize_columns
  before_create { self.position = (GuideTable.where(guide_chapter_id: guide_chapter_id).maximum(:position) || 0) + 1 if position.to_i.zero? }

  scope :ordered, -> { order(:position, :id) }
  scope :readable_by, ->(user) { where(guide_chapter_id: GuideChapter.readable_by(user).select(:id)) }

  def column_ids = columns.map { |column| column["id"] }

  def column(id) = columns.find { |column| column["id"] == id.to_s }

  def self.new_column_id = SecureRandom.alphanumeric(8).downcase

  private

  def normalize_columns
    self.columns = Array(columns).map do |raw|
      column = raw.to_h.stringify_keys
      type = TYPES.include?(column["type"]) ? column["type"] : "text"
      {
        "id" => column["id"].to_s.presence || GuideTable.new_column_id,
        "name" => column["name"].to_s.strip.first(80),
        "type" => type,
        "options" => Array(column["options"]).filter_map do |option|
          option = option.to_h.stringify_keys
          label = option["label"].to_s.strip.first(60)
          next if label.empty?

          { "label" => label, "tint" => TINTS.include?(option["tint"]) ? option["tint"] : "grey" }
        end.uniq { |option| option["label"] },
        "width" => (column["width"].presence || DEFAULT_WIDTHS[type]).to_i.clamp(80, 640)
      }
    end
    self.frozen_columns = frozen_columns.to_i.clamp(0, columns.size)
  end

  def columns_are_valid
    errors.add(:columns, "sont trop nombreuses (#{MAX_COLUMNS} au plus)") if columns.size > MAX_COLUMNS
    errors.add(:columns, "doivent toutes avoir un nom") if columns.any? { |column| column["name"].blank? }
    errors.add(:columns, "ont un identifiant en double") if column_ids.uniq.size != column_ids.size
    errors.add(:columns, "ont un identifiant illisible") if column_ids.any? { |id| !id.match?(/\A[a-z0-9]{1,16}\z/) }
  end
end
