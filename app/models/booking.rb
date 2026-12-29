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
  # PublicActivity
  include PublicActivity::Model
  include CountedAsRevenue
  tracked owner: Proc.new{ |controller, model| controller.current_user rescue nil }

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

  has_paper_trail
  has_soft_deletion default_scope: true

  has_rich_text :public_notes

  scope :current_and_future, -> { where("to_date >= ?", Date.today).order(from_date: :asc) }
  scope :past, -> { where("to_date < ?", Date.today).order(from_date: :desc) }

  attr_accessor :invoice_wanted
  attr_accessor :room_ids
  # `booking_type` (lodging || rooms) est désormais une COLONNE (epic #81,
  # Phase 5) : le mode d'occupation est persisté à la création, la dérivation
  # depuis les Reservation (`rooms_only_occupation?`) ne sert plus que de
  # secours pour le legacy (colonne nil).
  attr_accessor :tier_lodgings
  attr_accessor :tier_rooms
  attr_accessor :terms_approval
  attr_accessor :newsletter_subscription
  # Coupe l'email client au prochain update (issue #76) : la propagation de statut
  # depuis les actions rapides admin ne doit pas spammer le client — même
  # philosophie anti-email que `Stays::AdminUpdater`.
  attr_accessor :skip_customer_notification

  # Identité du réservataire : un PRÉNOM pour un particulier, mais une
  # organisation (« École de Godinne ») n'en a pas — son identité, c'est son nom
  # de groupe. On exige donc au moins un des trois champs d'identité plutôt que
  # d'obliger l'équipe à inventer un prénom pour satisfaire le formulaire.
  validate :contact_identity_present
  validates_presence_of :from_date,
                        message: "Veuillez préciser votre date d'arrivée"
  validates_presence_of :to_date,
                        message: "Veuillez préciser votre date de départ"
  validates :email,
            email_format: { message: "L'adresse email fournie ne semble pas valide" },
            allow_blank: true
  validates :adults, 
            numericality: { greater_than: 0, message: "Veuillez préciser le nombre d'adultes" }
  # validates_presence_of :lastname,
  #                       message: "Veuillez préciser votre nom"
  # validates_presence_of :email,
  #                       message: "Veuillez préciser votre adresse email"
  # validates_presence_of :payment_method,
  #                       message: "Veuillez spécifier votre moyen de paiement"

  before_create :generate_token
  after_update :notify_customer_on_update

  accepts_nested_attributes_for :payments, 
                                allow_destroy: true,
                                reject_if: lambda { |attributes| attributes['amount'].to_f.zero? }

  def self.search(query)
    return none if query.blank?
    if query.match?(/\A-?\d+(\.\d+)?\z/) # numeric
      normalized_price_query = query.gsub(',', '.')
      price_query = normalized_price_query.to_f.round(2) * 100
    else
      price_query = -9999
    end
    where(
      "group_name ILIKE :query OR email ILIKE :query OR firstname ILIKE :query OR lastname ILIKE :query OR token ILIKE :query OR price_cents = :price_query", 
      query: "%#{query}%", 
      price_query: price_query
    ).order(from_date: :desc)
  end

  def beds_count
    adults + children
  end

  def canceled?
    status == "canceled"
  end

  def confirmed?
    status == "confirmed"
  end

  def current?
    (from_date..to_date).cover?(Date.today)
  end

  def declined?
    status == "declined"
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

  def generate_token
    validity = Proc.new { |token| Booking.where(token: token).first.nil? }
    begin
      generated_token = SecureRandom.hex(8)[0, 8]
      generated_token = generated_token.encode("UTF-8")
    end while validity[generated_token] == false
    self.token = generated_token
  end

  # Formule d'appel des emails : « Bonjour Marie, », « Bonjour École de Godinne, »
  # pour une organisation sans prénom, « Bonjour, » quand on n'a rien — jamais
  # « Bonjour , ».
  def greeting
    contact = [firstname.presence, group_name.presence].compact.first
    contact.present? ? "Bonjour #{contact}," : "Bonjour,"
  end

  def has_options?
    option_partyhall? || option_pizza_party? || option_bread? || option_babysitting? || option_discgolf?
  end

  # Ne renvoie JAMAIS une chaîne vide : une organisation n'a ni prénom ni nom,
  # elle se désigne par son nom de groupe (cf. `contact_identity_present`).
  def name
    [firstname, lastname].compact_blank.join(" ").presence ||
      group_name.presence ||
      "Réservation"
  end

  def nights_count
    (self.to_date - self.from_date).to_i
  end

  def contact_identity_present
    return if [firstname, lastname, group_name].any?(&:present?)
    errors.add(:base, "Veuillez préciser un prénom, un nom ou un nom de groupe")
  end

  def notify_customer_on_update
    return if skip_customer_notification
    notify_on_status_change if saved_change_to_status? || saved_change_to_email?
    # notify_on_payment_status_change if saved_change_to_payment_status? || saved_change_to_email?
  end

  # def notify_on_payment_status_change
  #   BookingMailer.booking_partially_paid(self).deliver_now if partially_paid?
  #   BookingMailer.booking_paid(self).deliver_now if paid?
  # end

  def notify_on_status_change
    BookingMailer.booking_confirmed(self).deliver_now if confirmed?
    BookingMailer.booking_declined(self).deliver_now if declined?
    BookingMailer.booking_canceled(self).deliver_now if canceled?
    AdminMailer.booking_canceled(self).deliver_now if canceled?
  end

  def paid?
    payment_status == "paid"
  end

  def partially_paid?
    payment_status == "partially_paid"
  end

  def pending?
    status == "pending"
  end

  def undefined_price?
    tier == "non défini"
  end

  def set_payment_status
    if self.payments.paid.sum(:amount_cents) >= self.price_cents
      status = "paid"
    elsif self.payments.paid.sum(:amount_cents) > 0.0
      status = "partially_paid"
    else
      status = "pending"
    end
    self.update(payment_status: status)
  end
end
