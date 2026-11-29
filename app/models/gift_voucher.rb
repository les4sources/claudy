# Bon cadeau des 4 Sources (Michael, 2026-11-29).
#
# Un MONTANT en euros, un code à donner à l'Accueil, deux ans de validité. On
# l'achète en ligne (Stripe Checkout, `GiftVouchers::StartOnlinePurchase`) ou à
# l'accueil (`GiftVouchers::RecordDeskSale`). Il s'utilisera sur un
# hébergement, une salle, une activité du catalogue ou la location du matériel
# de disc-golf — pas sur les repas (lot 2 : imputation sur la fiche séjour).
#
# Le statut est DÉRIVÉ, comme celui d'un pack de coworking : pas de colonne qui
# pourrait contredire `paid_at`, `expires_on` ou la soft deletion.
#
# En comptabilité, l'argent d'un bon est une DETTE (489100) jusqu'à son usage :
# voir `Finance::VentilateStripePayout` pour la vente en ligne.
class GiftVoucher < ApplicationRecord
  # Le compte de passif des bons vendus et pas encore utilisés (créé par la
  # migration ; 489000 est déjà celui des comptes courants des sourciers).
  LIABILITY_ACCOUNT_CODE = "489100".freeze
  # La catégorie posée dans les métadonnées Stripe : c'est elle qui range
  # l'encaissement au passif au lieu d'une recette.
  STRIPE_CATEGORY = "bon_cadeau".freeze

  PRESET_AMOUNTS_EUROS = [50, 100, 150, 200].freeze
  MIN_AMOUNT_EUROS = 20
  MAX_AMOUNT_EUROS = 2_000
  VALIDITY_YEARS = 2

  SALE_CHANNELS = %w[online desk].freeze
  PAYMENT_METHODS = %w[card cash bank_transfer].freeze
  PAYMENT_METHOD_LABELS = { "card" => "Carte (en ligne)", "cash" => "Liquide", "bank_transfer" => "Virement" }.freeze
  STATUS_LABELS = {
    "pending" => "Paiement en attente",
    "active" => "Valable",
    "used" => "Utilisé",
    "expired" => "Expiré",
    "canceled" => "Annulé"
  }.freeze

  # Sans 0/O, 1/I/L : un code se lit au téléphone et se recopie d'un papier.
  CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789".chars.freeze

  has_paper_trail
  has_soft_deletion default_scope: true

  # Les utilisations du bon (lot 2) : chacune paie un séjour ou un coworking.
  has_many :redemptions, class_name: "GiftVoucherRedemption", dependent: :restrict_with_error

  before_validation :assign_code_and_token, on: :create
  before_validation :normalize_fields

  validates :code, :token, presence: true, uniqueness: true
  validates :buyer_name, presence: { message: "est obligatoire" }
  validates :buyer_email, presence: { message: "est obligatoire" },
                          format: { with: URI::MailTo::EMAIL_REGEXP, message: "n'a pas l'air d'une adresse email", allow_blank: true }
  validates :amount_cents, numericality: {
    only_integer: true,
    greater_than_or_equal_to: MIN_AMOUNT_EUROS * 100,
    less_than_or_equal_to: MAX_AMOUNT_EUROS * 100,
    message: "doit être compris entre #{MIN_AMOUNT_EUROS} et #{MAX_AMOUNT_EUROS} €"
  }
  validates :sale_channel, inclusion: { in: SALE_CHANNELS }
  validates :payment_method, inclusion: { in: PAYMENT_METHODS }
  validates :recipient_name, length: { maximum: 80 }
  validates :message, length: { maximum: 400, message: "est trop long (400 caractères au plus)" }
  validate :recipient_delivery_is_valid

  # Jusqu'où on peut programmer l'envoi à la personne.
  MAX_SEND_DELAY = 1.year

  scope :ordered, -> { order(created_at: :desc) }
  scope :paid, -> { where.not(paid_at: nil) }
  scope :unpaid, -> { where(paid_at: nil) }
  # Les bons payés dont l'envoi à la personne tombe aujourd'hui (ou plus tôt,
  # si la tâche quotidienne a sauté un jour) et n'est pas encore parti.
  scope :due_for_recipient, lambda { |on = Date.current|
    paid.where.not(recipient_email: nil).where(recipient_email_sent_at: nil).where(send_on: ..on)
  }

  # Les messages d'erreur s'affichent au client, en français quelle que soit
  # la langue de l'interface.
  ATTRIBUTE_LABELS = {
    "buyer_name" => "Ton nom", "buyer_email" => "Ton email", "amount_cents" => "Le montant",
    "recipient_name" => "Le prénom", "message" => "Le petit mot",
    "recipient_email" => "L'email de la personne", "send_on" => "La date d'envoi"
  }.freeze

  def self.human_attribute_name(attribute, options = {})
    ATTRIBUTE_LABELS.fetch(attribute.to_s) { super }
  end

  # La saison des fêtes : du 1er décembre au 6 janvier (l'Épiphanie).
  def self.festive_season?(on = Date.current)
    on.month == 12 || (on.month == 1 && on.day <= 6)
  end

  def self.amount_label(cents) = Money.new(cents, "EUR").format(no_cents_if_whole: true)

  def amount_label = self.class.amount_label(amount_cents)

  def paid? = paid_at.present?

  def expired?(on = Date.current) = expires_on.present? && expires_on < on

  def status(on = Date.current)
    return "canceled" if deleted_at.present?
    return "pending" unless paid?
    return "used" unless balance_cents.positive?
    return "expired" if expired?(on)

    "active"
  end

  # Un bon peut payer : encaissé, pas annulé, pas expiré, avec un solde.
  def usable?(on = Date.current) = status(on) == "active"

  def status_label = STATUS_LABELS.fetch(status, status)

  def payment_method_label = PAYMENT_METHOD_LABELS.fetch(payment_method, payment_method)

  def online? = sale_channel == "online"

  # L'acheteur a demandé qu'on envoie le bon directement à la personne.
  def sent_to_recipient? = recipient_email.present?

  def recipient_email_sent? = recipient_email_sent_at.present?

  # « aujourd'hui » ou « le 24 décembre 2026 », pour les textes au client.
  def send_on_label
    return "aujourd'hui" if send_on.blank? || send_on <= Date.current

    "le #{I18n.l(send_on, format: :long).squish}"
  end

  # L'envoi à la personne attend sa date (le bon est payé, la date à venir).
  def recipient_delivery_scheduled?(on = Date.current)
    sent_to_recipient? && !recipient_email_sent? && send_on.present? && send_on > on
  end

  # Le solde restant : le montant moins ce qui a déjà servi.
  def balance_cents = amount_cents - used_cents

  def used_cents = redemptions.sum(:amount_cents).to_i

  def balance_label = self.class.amount_label(balance_cents)

  # Retrouve un bon à partir de ce que tape l'accueil : casse, espaces et
  # tirets n'y changent rien (« 4s abcd efgh » = « 4S-ABCD-EFGH »).
  def self.find_by_typed_code(typed)
    compact = typed.to_s.upcase.gsub(/[^A-Z0-9]/, "")
    compact = compact.delete_prefix("4S")
    return nil unless compact.length == 8

    find_by(code: "4S-#{compact[0, 4]}-#{compact[4, 4]}")
  end

  # Marque le bon payé et fixe sa validité à partir du jour de l'encaissement.
  # Idempotent : un webhook rejoué ne repousse pas la date d'expiration.
  def mark_paid!(at: Time.current, **stripe)
    return false if paid?

    update!(paid_at: at, expires_on: (at.to_date + VALIDITY_YEARS.years), **stripe.compact)
    true
  end

  def to_param = id.to_s

  private

  def assign_code_and_token
    self.token ||= SecureRandom.urlsafe_base64(18)
    self.code ||= loop do
      candidate = "4S-#{random_block}-#{random_block}"
      break candidate unless self.class.unscoped.exists?(code: candidate)
    end
  end

  def random_block = Array.new(4) { CODE_ALPHABET[SecureRandom.random_number(CODE_ALPHABET.size)] }.join

  def normalize_fields
    self.buyer_email = buyer_email.to_s.strip.downcase.presence
    self.buyer_name = buyer_name.to_s.squish.presence
    self.recipient_name = recipient_name.to_s.squish.presence
    self.message = message.to_s.strip.presence
    self.recipient_email = recipient_email.to_s.strip.downcase.presence
    self.send_on = nil if recipient_email.blank?
    self.send_on ||= Date.current if recipient_email.present?
  end

  def recipient_delivery_is_valid
    return if recipient_email.blank?

    unless recipient_email.match?(URI::MailTo::EMAIL_REGEXP)
      errors.add(:recipient_email, "n'a pas l'air d'une adresse email")
    end
    return unless send_on_changed? && send_on.present?

    if send_on < Date.current
      errors.add(:send_on, "est déjà passée")
    elsif send_on > Date.current + MAX_SEND_DELAY
      errors.add(:send_on, "est trop loin (un an au plus)")
    end
  end
end
