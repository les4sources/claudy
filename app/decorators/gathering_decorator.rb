class GatheringDecorator < ApplicationDecorator
  delegate_all
  decorates_association :gathering_category

  def display_name
    object.name.presence || default_name
  end

  def default_name
    "#{object.gathering_category.name} du #{h.l(object.starts_at.to_date)}"
  end

  def color
    object.gathering_category.color
  end

  def date_range
    if single_day?
      "#{h.l(object.starts_at.to_date, format: :long)} · #{time_only(object.starts_at)}–#{time_only(object.ends_at)}"
    else
      "Du #{h.l(object.starts_at.to_date)} au #{h.l(object.ends_at.to_date)}"
    end
  end

  def single_day?
    object.starts_at.to_date == object.ends_at.to_date
  end

  def time_only(datetime)
    datetime.strftime("%H:%M").sub(":00", "h").sub(":", "h")
  end

  def full_day?
    single_day? && object.starts_at.seconds_since_midnight == 0 &&
      (object.ends_at - object.starts_at) >= 23.hours
  end
end
