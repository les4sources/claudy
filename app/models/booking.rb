# == Schema Information
#
# Table name: bookings
#
#  id                 :bigint           not null, primary key
#  adults             :integer
#  babies             :integer          default(0)
#  bedsheets          :boolean
#  booking_type       :string
#  children           :integer
#  comments           :text
#  contract_status    :string
#  deleted_at         :datetime
#  departure_time     :string
#  email              :string
#  estimated_arrival  :string
#  firstname          :string
#  from_date          :date
#  group_name         :string
#  invoice_status     :string
#  lastname           :string
#  notes              :text
#  option_babysitting :boolean
#  option_bread       :boolean
#  option_discgolf    :boolean
#  option_partyhall   :boolean
#  option_pizza_party :boolean
#  payment_method     :string
#  payment_status     :string
#  phone              :string
#  platform           :string
#  price_cents        :integer
#  public_notes       :text
#  shown_price_cents  :integer          default(0), not null
#  status             :string
#  tier               :string
#  to_date            :date
#  token              :string
#  towels             :boolean
#  wifi               :boolean          default(FALSE)
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  lodging_id         :bigint
#
# Indexes
#
#  index_bookings_on_lodging_id  (lodging_id)
#
# Foreign Keys
#
#  fk_rails_...  (lodging_id => lodgings.id)
#
class Booking < ApplicationRecord
  include HasPublicToken
  include ReservedByContact
  include TrackedByCurrentUser
  include CountedAsRevenue

  # Relationships
  has_many :reservations, dependent: :destroy
  has_many :rooms, through: :reservations
  has_many :payments, inverse_of: :booking do
    def persisted
      reject { |payment| !payment.persisted? }
    end
  end

  belongs_to :lodging, optional: true

  # Consultations de la page web privée du client (issue #16).
  has_many :page_views, class_name: "BookingPageView", dependent: :destroy

  # Read-side inverse of the Stay graph (tranche 1, strangler pattern). No FK on
  # bookings — the join lives in stay_items, preserving coexistence.
  has_one :stay_item, as: :bookable
  has_one :stay, through: :stay_item

  monetize :price_cents, allow_nil: true

  has_public_token { SecureRandom.hex(4) }
  has_paper_trail
  has_soft_deletion default_scope: true

  has_rich_text :public_notes

  validates_presence_of :from_date,
                        message: "Veuillez préciser votre date d'arrivée"
  validates_presence_of :to_date,
                        message: "Veuillez préciser votre date de départ"
  validates :adults, 
            numericality: { greater_than: 0, message: "Veuillez préciser le nombre d'adultes" }

  accepts_nested_attributes_for :payments, 
                                allow_destroy: true,
                                reject_if: lambda { |attributes| attributes['amount'].to_f.zero? }

  def beds_count
    adults + children
  end

  def for_rooms?
    rooms.where.not(level: -1).any?
  end

  # Occupation « chambres seules » (epic #81, Phase 5) : le Booking ne réserve
  # qu'un SOUS-ENSEMBLE des chambres de son gîte (et non le gîte entier). Dérivé
  # des Reservation comparées à l'ensemble des chambres du gîte — aucun drapeau
  # persisté (le `booking_type` est un attr_accessor non stocké). Sert au
  # préremplissage du form d'édition Séjour pour rétablir le bon mode.
  def rooms_only_occupation?
    return false if lodging.blank?
    reserved = reservations.map(&:room_id).uniq.compact
    return false if reserved.empty?

    lodging_room_ids = lodging.rooms.pluck(:id).uniq
    (reserved - lodging_room_ids).empty? && reserved.sort != lodging_room_ids.sort
  end

  # Mode d'occupation effectif : la colonne persistée fait foi (fiable même si
  # l'ensemble des chambres du gîte évolue après coup — revue Forge F2) ; pour le
  # legacy (colonne nil), on retombe sur la dérivation depuis les Reservation.
  def rooms_mode?
    return booking_type == "rooms" if booking_type.present?

    rooms_only_occupation?
  end

  def from_airbnb?
    platform == "airbnb"
  end

  def from_bookingdotcom?
    platform == "bookingdotcom"
  end

  def from_web?
    platform == "web"
  end

  def has_options?
    option_partyhall? || option_pizza_party? || option_bread? || option_babysitting? || option_discgolf?
  end

  def nights_count
    (self.to_date - self.from_date).to_i
  end

  def unnamed_label = "Réservation"

  def notify_on_status_change
    BookingMailer.booking_confirmed(self).deliver_now if confirmed?
    BookingMailer.booking_declined(self).deliver_now if declined?
    BookingMailer.booking_canceled(self).deliver_now if canceled?
    AdminMailer.booking_canceled(self).deliver_now if canceled?
  end

  def set_payment_status
    paid_cents = payments.paid.sum(:amount_cents)
    settled = if paid_cents >= price_cents then "paid"
              elsif paid_cents.positive? then "partially_paid"
              else "pending"
              end
    update(payment_status: settled)
  end

  def undefined_price?
    tier == "non défini"
  end
end
