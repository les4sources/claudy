class PaymentDecorator < ApplicationDecorator
  delegate_all
  decorates_association :booking

  def amount
    h.number_to_currency(object.amount)
  end

  # Stay-first (epic #26, Phase 2) : un paiement peut désormais n'avoir AUCUN
  # booking (séjour sans hébergement). L'admin liste tous les paiements — il doit
  # donc retomber sur le séjour au lieu de planter sur un `booking_path(nil)`.
  def linked_to_booking?
    object.booking_id.present?
  end

  # Un paiement de COWORKING n'a par conception ni booking ni séjour : il est
  # ancré sur un `CoworkingPack` (cf. la validation
  # `anchored_on_stay_or_coworking_pack` du modèle, qui impose l'un OU l'autre).
  def linked_to_coworking?
    object.coworking_pack_id.present?
  end

  def linked_name
    return booking_name if linked_to_booking?
    return object.coworking_pack&.customer&.name.presence || "Coworking" if linked_to_coworking?

    object.stay&.customer&.name.presence || "Séjour"
  end

  # Cible du lien, dans l'ordre : booking, pack de coworking, séjour. nil s'il
  # n'y a rien — la vue rend alors du texte.
  #
  # C'est ici que /payments tombait : le paiement de coworking n'ayant pas de
  # séjour, on appelait `stay_path(nil)` → UrlGenerationError, et UNE ligne
  # faisait tomber TOUTE la page. `linked_name` gérait déjà le nil, pas le chemin.
  def linked_path
    return h.booking_path(object.booking_id) if linked_to_booking?
    return h.coworking_pack_path(object.coworking_pack_id) if linked_to_coworking?

    object.stay ? h.stay_path(object.stay) : nil
  end

  def linked_payment_status
    return booking_payment_status if linked_to_booking?

    StayDecorator.new(object.stay).payment_status_badge if object.stay
  end

  def linked_date_range
    return booking_date_range if linked_to_booking?

    StayDecorator.new(object.stay).date_range if object.stay
  end

  # --- Email « Paiement reçu » à la compta (AdminMailer#payment_received) ---
  # Michael 2026-10-19 : l'email ne disait que « on a reçu un paiement » et
  # obligeait à ouvrir Claudy pour savoir qui avait payé quoi. Ces trois
  # libellés en texte brut (l'objet d'un email n'accepte pas de HTML) disent
  # le client, les dates et la nature du paiement.

  # Le séjour d'abord (nom du client, ou de la réservation d'origine sur un
  # séjour fourre-tout), puis le booking historique ou le pack de coworking.
  def admin_client_label
    label = object.stay ? StayDecorator.new(object.stay).display_name : linked_name
    h.strip_tags(label.to_s).squish.presence || "Client inconnu"
  end

  # nil quand le paiement n'a pas de dates (pack de coworking).
  def admin_dates_label
    return nil if linked_to_coworking? && object.stay.nil?

    dates = object.stay ? StayDecorator.new(object.stay).date_range : linked_date_range
    h.strip_tags(dates.to_s).squish.presence
  end

  # Acompte, solde ou paiement intermédiaire, lu APRÈS l'encaissement (le
  # paiement est déjà `paid` quand l'email part).
  def admin_nature_label
    return "Pack de coworking" if linked_to_coworking? && object.stay.nil?

    stay = object.stay
    return nil if stay.nil?

    total = stay.total_amount_cents.to_i
    if total.positive? && object.amount_cents >= total
      "Montant total du séjour"
    elsif !stay.payments.paid.where.not(id: object.id).exists?
      "Acompte"
    elsif stay.balance_due_cents <= 0
      "Solde"
    else
      "Paiement partiel"
    end
  end

  # Ce qui reste à encaisser sur le séjour après ce paiement (exigible).
  def admin_balance_due
    stay = object.stay
    return nil if stay.nil?

    h.number_to_currency([stay.balance_due_cents, 0].max / 100.0)
  end

  def admin_stay_total
    stay = object.stay
    return nil if stay.nil? || !stay.total_amount_cents.to_i.positive?

    h.number_to_currency(stay.total_amount_cents / 100.0)
  end

  def booking_date_range
    booking.date_range
  rescue
    booking = get_deleted_booking(booking_id)
    booking.date_range
  end

  def booking_name
    booking.group_or_name
  rescue
    booking = get_deleted_booking(booking_id)
    booking.group_or_name
  end

  def booking_payment_status
    booking.payment_status
  rescue
    booking = get_deleted_booking(booking_id)
    booking.payment_status
  end

  def created_at(format: :default)
    h.l(object.created_at.to_date, format: format)
  end

  # La date QUI FAIT FOI pour l'affichage : l'encaissement saisi, ou à défaut la
  # saisie. Toutes les vues doivent passer par ici plutôt que par `created_at`,
  # sinon un virement reçu le 3 et encodé le 17 se lit au 17.
  # Exception : un paiement repris sans date (`Payment#date_unknown?`) ne montre
  # pas sa date de reprise, qui passerait pour une date d'encaissement.
  def payment_date(format: :default)
    return "Date non disponible" if object.date_unknown?

    h.l(object.effective_date, format: format)
  end

  # Infobulle de traçabilité : quand la date affichée est une date
  # d'encaissement saisie à la main, on garde la date d'encodage sous la souris.
  def payment_date_title
    if object.date_unknown?
      return "Repris le #{created_at(format: :ddmmyyyy)} de l'ancienne réservation d'espace, " \
             "qui ne gardait pas la date du paiement"
    end
    return nil if object.paid_on.blank?

    "Encodé le #{created_at(format: :ddmmyyyy)}"
  end

  # `card` est le moyen posé par TOUT paiement en ligne du funnel natif — acompte
  # comme solde (`Reservations::Builder`, `Payments::CreateBalanceService`) — et
  # proposé au clavier dans l'admin. Son absence ici affichait une ligne vide sur
  # la page client dès qu'un séjour était payé en ligne.
  #
  # Un moyen inconnu renvoie `nil` plutôt qu'un `<p>` vide : les appelants
  # retombent alors sur le montant (`payment.line.presence || payment.amount`),
  # ce que le paragraphe vide empêchait — il était « présent » sans rien dire.
  def line
    line_content = case object.payment_method
      when Payment::OTA_METHOD
        "Payé #{amount} via Airbnb ou Booking"
      when "airbnb"
        "Payé #{amount} via Airbnb"
      when "bookingdotcom"
        "Payé #{amount} via Booking.com"
      when "bank_transfer"
        "Payé #{amount} par virement bancaire"
      when "cash"
        "Payé #{amount} en liquide"
      when "card", "stripe"
        "Payé #{amount} en ligne"
      when Payment::TRANCHESDEVIE_METHOD
        "Payé #{amount} sur Tranches de Vie (Pizza Party)"
      end
    return nil if line_content.nil?

    h.content_tag(:p, line_content, class: "text-sm text-gray-900")
  end

  def payment_method
    case object.payment_method
    when Payment::OTA_METHOD
      "Via Airbnb ou Booking"
    when "airbnb"
      "Via Airbnb"
    when "bookingdotcom"
      "Booking.com"
    when "bank_transfer"
      "Virement"
    when "cash"
      "Liquide"
    when "card", "stripe"
      "En ligne"
    when Payment::TRANCHESDEVIE_METHOD
      "Tranches de Vie (Pizza Party)"
    when Payment::GIFT_VOUCHER_METHOD
      "Bon cadeau"
    end
  end

  def payment_method_emoji
    case object.payment_method
    when "cash"
      h.content_tag(:div, "💶", class: "ml-1")
    when "bank_transfer"
      h.content_tag(:div, "🏦", class: "ml-1")
    when "card", "stripe"
      h.content_tag(:div, "💳", class: "ml-1")
    when Payment::TRANCHESDEVIE_METHOD
      h.content_tag(:div, "🍕", class: "ml-1")
    when Payment::GIFT_VOUCHER_METHOD
      h.content_tag(:div, "🎁", class: "ml-1")
    when Payment::OTA_METHOD
      h.content_tag(:div, "🏨", class: "ml-1")
    when "airbnb"
      h.render("shared/airbnb_icon")
    when "bookingdotcom"
      h.render("shared/bookingdotcom_icon")
    end
  end

  def status
    shared_classes = "payment-#{object.id}-status text-xs font-medium mr-2 px-2.5 py-0.5 rounded"
    case object.status
    when "pending"
      h.content_tag(:span, "En attente", class: "#{shared_classes} bg-red-200 text-red-800")
    when "paid"
      h.content_tag(:span, "Payé", class: "#{shared_classes} bg-green-200 text-green-800")
    when "refunded"
      h.content_tag(:span, "Remboursé", class: "#{shared_classes} bg-gray-200 text-gray-600 line-through")
    end
  end

  def tr_class
    if object.status == "paid"
      "text-gray-900"
    else
      "text-gray-500"
    end
  end

  def updated_at(format: :default)
    h.l(object.updated_at.to_date, format: format)
  end

  private

  def get_deleted_booking(booking_id)
    Booking.unscoped.find(booking_id)&.decorate
  end
end
