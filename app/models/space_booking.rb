# == Schema Information
#
# Table name: space_bookings
#
#  id                   :bigint           not null, primary key
#  advance_amount_cents :integer
#  arrival_time         :string
#  contract_status      :string
#  deleted_at           :datetime
#  departure_time       :string
#  deposit_amount_cents :integer
#  email                :string
#  firstname            :string
#  from_date            :date
#  group_name           :string
#  invoice_status       :string
#  lastname             :string
#  notes                :text
#  option_beamer        :boolean          default(FALSE)
#  option_kitchenware   :boolean          default(FALSE)
#  option_tables        :boolean          default(FALSE)
#  option_wifi          :boolean          default(FALSE)
#  paid_amount_cents    :integer
#  payment_method       :string
#  payment_status       :string
#  persons              :string
#  phone                :string
#  price_cents          :integer
#  public_notes         :text
#  status               :string
#  tier                 :string
#  to_date              :date
#  token                :string
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  event_id             :bigint
#
# Indexes
#
#  index_space_bookings_on_event_id  (event_id)
#
# Foreign Keys
#
#  fk_rails_...  (event_id => events.id)
#
class SpaceBooking < ApplicationRecord
  include HasPublicToken
  include ReservedByContact
  include CountedAsRevenue

  include TrackedByCurrentUser

  # Relationships
  has_many :space_reservations, dependent: :destroy
  has_many :spaces, through: :space_reservations
  belongs_to :event, optional: true

  # Read-side inverse of the Stay graph (tranche 1, strangler pattern).
  has_one :stay_item, as: :bookable
  has_one :stay, through: :stay_item

  # Versioning
  has_public_token { SecureRandom.hex(4) }
  has_paper_trail
  has_soft_deletion default_scope: true

  monetize :advance_amount_cents, allow_nil: true
  monetize :paid_amount_cents, allow_nil: true
  monetize :deposit_amount_cents, allow_nil: true
  monetize :price_cents, allow_nil: true

  has_rich_text :public_notes

  validates_presence_of :from_date,
                        message: "Veuillez préciser la date d'arrivée"
  validates_presence_of :to_date,
                        message: "Veuillez préciser la date de départ"

  def has_options?
    option_kitchenware? || option_beamer? || option_wifi? || option_tables?
  end

  def unnamed_label = "Réservation d'espace"

  def notify_on_status_change
    SpaceBookingMailer.space_booking_confirmed(self).deliver_now if confirmed?
    SpaceBookingMailer.space_booking_declined(self).deliver_now if declined?
    SpaceBookingMailer.space_booking_canceled(self).deliver_now if canceled?
    AdminMailer.space_booking_canceled(self).deliver_now if canceled?
  end

  def paid_percent
    return 0 unless price_cents.to_i.positive?

    paid_amount_cents.to_i * 100.0 / price_cents
  end
end
