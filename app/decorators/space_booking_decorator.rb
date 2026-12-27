class SpaceBookingDecorator < ApplicationDecorator
  delegate_all

  decorates_association :event
  decorates_association :space_reservations

  def self.collection_decorator_class
    PaginatingDecorator
  end

  def advance_amount
    h.humanized_money_with_symbol(object.advance_amount)
  end

  # Rendu i18n (issue #15, Phase 3) : la page client à jeton s'affiche en FR/NL/EN.
  # Hors de cette page (admin, comptabilité, mailers), la locale reste le FR par
  # défaut, donc le rendu est inchangé au caractère près.
  def duration
    key = case object&.space_reservations&.first&.duration
          when "2h" then "two_hours"
          when "evening" then "evening"
          when "day" then "day"
          when "halfday" then "halfday"
          when "fullday" then "fullday"
          when "see_notes" then "see_notes"
          else "unspecified"
          end
    h.t("public.space_bookings.duration.#{key}")
  end

  # Rendu i18n (issue #15, Phase 3) : les connecteurs « le / du … au … » vivent
  # dans les YAML (scope public.space_bookings.date_range). FR inchangé.
  def date_range
    if from_date == to_date
      h.t("public.space_bookings.date_range.single", date: from_date)
    else
      h.t("public.space_bookings.date_range.range", from: from_date, to: to_date)
    end
  end

  def deposit_amount
    h.humanized_money_with_symbol(object.deposit_amount)
  end

  def email
    object.email.present? ? h.mail_to(object.email) : "-"
  end

  def from_date(format: :short)
    l(object.from_date, format: format)
  end

  def group_or_name
    classes = object.deleted? ? "line-through" : nil
    if object.group_name.presence
      h.content_tag(:span, group_name, class: classes)
    else
      h.content_tag(:span, name, class: classes)
    end
  end

  def invoice_status
    case object.invoice_status
    when nil
      "Non requise"
    when "requested"
      "À fournir"
    when "sent"
      "Envoyée ✔"
    end
  end

  def name
    "#{object.firstname} #{object.lastname}"
  end

  def paid_amount
    h.humanized_money_with_symbol(object.paid_amount)
  end

  # Rendu i18n (issue #15, Phase 3). FR par défaut hors page client à jeton.
  def payment_method
    case object.payment_method
    when "cash"
      h.t("public.space_bookings.payment_method.cash")
    when "bank_transfer"
      h.t("public.space_bookings.payment_method.bank_transfer")
    end
  end

  def payment_status
    shared_classes = "text-xs font-medium mr-2 px-2.5 py-0.5 rounded"
    case object.payment_status
    when "pending"
      h.content_tag(:span, "Non payée", class: "#{shared_classes} bg-red-200 text-red-800")
    when "partially_paid"
      h.content_tag(:span, "Payée partiellement", class: "#{shared_classes} bg-yellow-200 text-yellow-800")
    when "paid"
      h.content_tag(:span, "Payée", class: "#{shared_classes} bg-green-200 text-green-800")
    else
      h.content_tag(:span, object.payment_status, class: "#{shared_classes} bg-gray-100 text-gray-800")
    end
  end

  def phone
    object.phone.present? ? object.phone : "-"
  end

  def price
    h.humanized_money_with_symbol(object.price)
  end

  def public__name
    "#{object.firstname} #{object.lastname}"
  end

  def status
    shared_classes = "text-sm font-medium mr-2 px-2.5 py-0.5 rounded"
    if object.deleted?
      h.content_tag(:span, "Supprimée", class: "#{shared_classes} bg-red-100 text-red-800 dark:bg-red-200 dark:text-red-900")
    else
      case object.status
      when "canceled"
        h.content_tag(:span, "Annulée", class: "#{shared_classes} bg-red-100 text-red-800 dark:bg-red-200 dark:text-red-900")
      when "confirmed"
        h.content_tag(:span, "Confirmée", class: "#{shared_classes} bg-green-100 text-green-800 dark:bg-green-200 dark:text-green-900")
      when "pending"
        h.content_tag(:span, "En attente", class: "#{shared_classes} bg-yellow-100 text-yellow-800 dark:bg-yellow-200 dark:text-yellow-900")
      else
        object.status
      end
    end
  end

  def to_date(format: :short)
    l(object.to_date, format: format)
  end

  def token
    h.link_to(
      object.token,
      h.public_space_booking_path(object.token),
      target: "_blank",
      class: "text-blue-500 border-b-2 border-blue-200 hover:text-blue-700 focus:text-blue-700"
    )
  end
end
