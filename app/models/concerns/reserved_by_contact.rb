# Ce qu'une réservation d'hébergement (`Booking`) et une réservation d'espace
# (`SpaceBooking`) ont en commun : la personne ou le groupe qui réserve, les
# statuts, la recherche et l'email envoyé quand le statut change.
#
# La classe dit son nom par défaut (`unnamed_label`) et les emails à envoyer
# (`notify_on_status_change`).
module ReservedByContact
  extend ActiveSupport::Concern

  included do
    scope :current_and_future, -> { where("to_date >= ?", Date.current).order(from_date: :asc) }
    scope :past, -> { where("to_date < ?", Date.current).order(from_date: :desc) }

    # Coupe l'email client au prochain update (issue #76). Posé par les services
    # qui propagent un statut DEPUIS le séjour (`Stays::QuickStatusUpdater`) : le
    # séjour porte son propre email de confirmation (`Stays::ConfirmationNotifier`).
    attr_accessor :skip_customer_notification

    # Un PRÉNOM pour un particulier, mais une organisation (« École de Godinne »)
    # n'en a pas : son identité, c'est son nom de groupe. On exige donc un des
    # trois champs, plutôt que d'obliger l'équipe à inventer un prénom.
    validate :contact_identity_present
    validates :email, email_format: { message: "L'adresse email fournie ne semble pas valide" }, allow_blank: true

    after_update :notify_customer_on_update
  end

  class_methods do
    def search(query)
      return none if query.blank?

      found = where("group_name ILIKE :query OR email ILIKE :query OR firstname ILIKE :query OR " \
                    "lastname ILIKE :query OR token ILIKE :query", query: "%#{sanitize_sql_like(query)}%")
      # Un nombre cherche aussi le prix exact : « 450 », « 450,50 ».
      if query.strip.match?(/\A\d+([.,]\d+)?\z/)
        found = found.or(where(price_cents: (query.strip.tr(",", ".").to_d * 100).round))
      end
      found.order(from_date: :desc)
    end
  end

  def canceled? = status == "canceled"
  def confirmed? = status == "confirmed"
  def declined? = status == "declined"
  def pending? = status == "pending"
  def paid? = payment_status == "paid"
  def partially_paid? = payment_status == "partially_paid"

  def current? = (from_date..to_date).cover?(Date.current)

  # Formule d'appel des emails : « Bonjour Marie, », « Bonjour École de Godinne, »
  # pour une organisation sans prénom, « Bonjour, » quand on n'a rien — jamais
  # « Bonjour , ».
  def greeting
    contact = firstname.presence || group_name.presence
    contact ? "Bonjour #{contact}," : "Bonjour,"
  end

  # Jamais vide : une organisation se désigne par son nom de groupe.
  def name = [firstname, lastname].compact_blank.join(" ").presence || group_name.presence || unnamed_label

  private

  def contact_identity_present
    return if [firstname, lastname, group_name].any?(&:present?)

    errors.add(:base, "Veuillez préciser un prénom, un nom ou un nom de groupe")
  end

  def notify_customer_on_update
    return if skip_customer_notification

    notify_on_status_change if saved_change_to_status? || saved_change_to_email?
  end
end
