module Projects
  # Quand c'est arrivé, comme on le dit : « il y a 5 min », « hier », « mardi »,
  # « 12 novembre ».
  module Ago
    module_function

    def call(time, now = Time.current)
      minutes = ((now - time) / 60).floor
      return "à l’instant" if minutes < 1
      return "il y a #{minutes} min" if minutes < 60

      date = time.in_time_zone.to_date
      today = now.in_time_zone.to_date
      case (today - date).to_i
      when 0 then "aujourd’hui à #{ShortHour.call(time.in_time_zone.strftime('%H:%M'))}"
      when 1 then "hier"
      when 2..6 then I18n.l(date, format: "%A")
      else day(date, today)
      end
    end

    # « mardi 22 décembre », pour dire de quand date la visite d'avant.
    def visit(time, now = Time.current)
      date = time.in_time_zone.to_date
      return call(time, now) if (now.in_time_zone.to_date - date).to_i < 2

      I18n.l(date, format: "%A %-d %B")
    end

    def day(date, today = Date.current) = I18n.l(date, format: date.year == today.year ? "%-d %B" : "%-d %B %Y")

    def weeks(time, now = Time.current)
      count = ((now - time) / 1.week).floor
      count > 1 ? "#{count} semaines" : "une semaine"
    end
  end
end
