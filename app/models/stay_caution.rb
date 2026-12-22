# Caution d'un séjour (Michael, 2026-12-22) : 50 € pour le matériel de
# disc-golf, par exemple. Reçue, puis rendue. Ce n'est PAS une recette : elle
# n'entre ni dans le total du séjour, ni dans ses paiements, ni en comptabilité.
# == Schema Information
#
# Table name: stay_cautions
#
#  id              :bigint           not null, primary key
#  amount_cents    :integer          not null
#  deleted_at      :datetime
#  label           :string           not null
#  notes           :text
#  received_at     :datetime
#  received_method :string
#  returned_at     :datetime
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  stay_id         :bigint           not null
#
# Indexes
#
#  index_stay_cautions_on_deleted_at  (deleted_at)
#  index_stay_cautions_on_stay_id     (stay_id)
#
# Foreign Keys
#
#  fk_rails_...  (stay_id => stays.id)
#
class StayCaution < ApplicationRecord
  RECEIVED_METHODS = { "cash" => "en espèces", "bank_transfer" => "par virement" }.freeze

  belongs_to :stay

  has_paper_trail
  has_soft_deletion default_scope: true

  monetize :amount_cents

  validates :label, presence: true
  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :received_method, inclusion: { in: RECEIVED_METHODS.keys }, allow_nil: true
  validate :returned_after_received

  scope :ordered, -> { order(:created_at, :id) }
  # En notre possession : à rendre une fois le groupe parti.
  scope :held, -> { where.not(received_at: nil).where(returned_at: nil) }

  def held? = received_at.present? && returned_at.nil?
  def returned? = returned_at.present?

  def receive!(method) = update!(received_at: Time.current, received_method: method)
  def return! = update!(returned_at: Time.current)

  # Revenir d'une étape, pour un clic de trop.
  def step_back!
    returned? ? update!(returned_at: nil) : update!(received_at: nil, received_method: nil)
  end

  private

  def returned_after_received
    errors.add(:base, "Une caution se rend une fois reçue.") if returned? && received_at.nil?
  end
end
