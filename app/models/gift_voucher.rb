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
    "expired" => "Expiré",
    "canceled" => "Annulé"
  }.freeze

  # Sans 0/O, 1/I/L : un code se lit au téléphone et se recopie d'un papier.
  CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789".chars.freeze

  has_paper_trail
  has_soft_deletion default_scope: true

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

  scope :ordered, -> { order(created_at: :desc) }
  scope :paid, -> { where.not(paid_at: nil) }
  scope :unpaid, -> { where(paid_at: nil) }

  def self.amount_label(cents) = Money.new(cents, "EUR").format(no_cents_if_whole: true)

  def amount_label = self.class.amount_label(amount_cents)

  def paid? = paid_at.present?

  def expired?(on = Date.current) = expires_on.present? && expires_on < on

  def status(on = Date.current)
    return "canceled" if deleted_at.present?
    return "pending" unless paid?
    return "expired" if expired?(on)

    "active"
  end

  def status_label = STATUS_LABELS.fetch(status, status)

  def payment_method_label = PAYMENT_METHOD_LABELS.fetch(payment_method, payment_method)

  def online? = sale_channel == "online"

  # Le solde restant. Tant que l'imputation sur un séjour n'existe pas (lot 2),
  # c'est le montant entier.
  def balance_cents = amount_cents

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
  end
end
