# == Schema Information
#
# Table name: van_bookings
#
#  id          :bigint           not null, primary key
#  deleted_at  :datetime
#  email       :string
#  firstname   :string
#  from_date   :date
#  group_name  :string
#  lastname    :string
#  notes       :text
#  phone       :string
#  price_cents :integer
#  status      :string
#  to_date     :date
#  token       :string
#  vehicles    :integer          default(1), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#
# Indexes
#
#  index_van_bookings_on_deleted_at             (deleted_at)
#  index_van_bookings_on_from_date_and_to_date  (from_date,to_date)
#
# Réservation de VAN / camping-car — epic #66, Phase 3. Même logique que le
# camping : occupe le calendrier via un `StayItem` polymorphe et consomme
# `vehicles` véhicules contre une CAPACITÉ GLOBALE (nombre de places véhicules du
# domaine). Tarif forfait/nuit/véhicule (`Pricing::Catalog::VAN_PER_NIGHT_CENTS`).
class VanBooking < ApplicationRecord
  include GlobalCapacityBookable

  # Capacité totale en VÉHICULES. DÉFAUT provisoire, surchargeable sans
  # redéploiement via `Setting` (issue #78) sous la clé `CAPACITY_SETTING_KEY`
  # — la constante reste la valeur de repli.
  TOTAL_CAPACITY = 5
  CAPACITY_SETTING_KEY = "van_total_capacity".freeze

  has_one :stay_item, as: :bookable
  has_one :stay, through: :stay_item

  has_paper_trail
  has_soft_deletion default_scope: true

  monetize :price_cents, allow_nil: true

  validates :vehicles, numericality: { only_integer: true, greater_than: 0 }

  before_create :generate_token

  scope :current_and_future, -> { where("to_date >= ?", Date.current).order(from_date: :asc) }
  scope :past, -> { where("to_date < ?", Date.current).order(from_date: :desc) }

  def self.capacity_units_column = :vehicles

  def capacity_units = vehicles.to_i

  def confirmed? = status == "confirmed"
  def pending?   = status == "pending"

  def name = "#{firstname} #{lastname}".strip

  def generate_token
    return if token.present?
    loop do
      self.token = SecureRandom.hex(8)
      break unless VanBooking.unscoped.exists?(token: token)
    end
  end
end
