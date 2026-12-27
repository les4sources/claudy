class EventDecorator < ApplicationDecorator
  delegate_all
  decorates_association :event_category

  def date_range
    if object.starts_at.to_date == object.ends_at.to_date
      h.l(object.starts_at.to_date)
    else
      "#{h.l(object.starts_at.to_date)} - #{h.l(object.ends_at.to_date)}"
    end
  end

  def sales_amount
    h.number_to_currency(object.sales_amount)
  end

  def url
    if object.url.presence
      h.link_to("Informations", object.url, target: "_blank", class: "claudy-link")
    end
  end
end
