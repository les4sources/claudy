class BookingDecorator < ApplicationDecorator
  delegate_all

  def self.collection_decorator_class
    PaginatingDecorator
  end

  def babies
    (object.babies || 0) > 0 ? object.babies : "aucun"
  end

  def children
    (object.children || 0) > 0 ? object.children : "aucun"
  end

  def bedsheets
    object.bedsheets? ? "OUI" : "non"
  end

  # Rendu i18n (issue #15) : la page client à jeton s'affiche en FR/NL/EN, donc la
  # phrase « du … au … » vit dans les YAML (scope `date_range`) et non en dur ici.
  # Le rendu FR est inchangé au caractère près.
  def date_range
    if object.from_date.year == object.to_date.year
      if object.from_date.month == object.to_date.month && object.from_date.year == Date.current.year
        # Même mois et année en cours
        h.t("date_range.same_month_current_year",
            from_day: object.from_date.day,
            to: l(object.to_date, format: :short))
      elsif object.from_date.month == object.to_date.month
        # Même mois, mais année différente de l'année en cours
        h.t("date_range.same_month_other_year",
            from_day: object.from_date.day,
            to_day: object.to_date.day,
            month_year: l(object.from_date, format: :month_year))
      else
        # Mêmes années, mois différents
        h.t("date_range.same_year",
            from: l(object.from_date, format: :short),
            to_day: object.to_date.day,
            to_month_year: l(object.to_date, format: :month_year))
      end
    else
      # Années différentes
      h.t("date_range.different_years",
          from_day: object.from_date.day,
          from_month_year: l(object.from_date, format: :month_year),
          to_day: object.to_date.day,
          to_month_year: l(object.to_date, format: :month_year))
    end
  end

  def email
    object.email.present? ? h.mail_to(object.email, object.email, class: "text-blue-500 border-b-2 border-blue-200 hover:text-blue-700 focus:text-blue-700") : "-"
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
    when "requested"
      "À fournir"
    when "sent"
      "Envoyée ✔"
    else
      "Non requise"
    end
  end

  # `Booking#name` (et non « prénom nom » recomposé ici) : une organisation sans
  # prénom ni nom retombe sur son nom de groupe, sinon la ligne du calendrier
  # s'affichait vide.
  def name
    if object.from_airbnb?
      h.raw(h.h(object.name) + h.render("shared/airbnb_icon"))
    elsif object.from_bookingdotcom?
      h.raw(h.h(object.name) + h.render("shared/bookingdotcom_icon"))
    elsif object.from_web?
      h.raw(h.h(object.name) + h.render("shared/web_icon"))
    else
      object.name
    end
  end

  def payment_method
    case object.payment_method
    when "cash"
      "En liquide à votre arrivée"
    when "bank_transfer"
      "Virement bancaire"
    when "airbnb"
      "Via Airbnb"
    when "bookingdotcom"
      "Via Booking.com"
    end
  end

  def payment_status
    shared_classes = "booking-#{object.id}-payment-status text-xs font-medium mr-2 px-2.5 py-0.5 rounded"
    case object.payment_status
    when "pending"
      h.content_tag(:span, "Non payée", class: "#{shared_classes} bg-red-200 text-red-800")
    when "partially_paid"
      h.content_tag(:span, "Payée partiellement", class: "#{shared_classes} bg-yellow-200 text-yellow-800")
    when "paid"
      h.content_tag(:span, "Payée", class: "#{shared_classes} bg-green-200 text-green-800")
    else
      if object.payment_status.presence
        h.content_tag(:span, object.payment_status, class: "#{shared_classes} bg-gray-100 text-gray-800")
      end
    end
  end

  def phone
    object.phone.present? ? object.phone : "-"
  end

  def price
    if object.undefined_price?
      "à définir"
    else
      h.humanized_money_with_symbol(object.price) 
    end
  end

  def public__name
    object.name
  end

  def status
    shared_classes = "text-xs font-medium mr-2 px-2.5 py-0.5 rounded"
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
      h.public_booking_path(object.token),
      target: "_blank",
      class: "text-blue-500 border-b-2 border-blue-200 hover:text-blue-700 focus:text-blue-700"
    )
  end

  def towels
    object.towels? ? "OUI" : "non"
  end

  # --- Statistiques de consultation de la page web client (issue #16) ---
end
