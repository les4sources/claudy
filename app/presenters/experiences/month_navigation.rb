module Experiences
  # Le mois affiché par un calendrier de créneaux, et les liens vers ses voisins.
  # Le bloc rend l'adresse de la page pour `{ month: "2027-01" }` (ou rien).
  class MonthNavigation
    def self.day(day, view:)
      { date: day.iso8601, weekday: view.l(day, format: "%a"), number: day.day, label: view.l(day, format: "%A %-d %B"),
        weekend: day.on_weekend?, today: day == Date.current }
    end

    def initialize(month, view:, &path)
      @month = month
      @view = view
      @path = path
    end

    def to_h
      {
        label: name(@month, "%B %Y"),
        previous: link(@month.prev_month),
        next: link(@month.next_month),
        current_url: (@path.call({}) unless @month == Date.current.beginning_of_month)
      }
    end

    private

    def link(month) = { label: name(month, "%B"), href: @path.call({ month: month.strftime("%Y-%m") }) }
    def name(month, format) = @view.l(month, format: format).upcase_first
  end
end
