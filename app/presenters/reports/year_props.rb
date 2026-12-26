module Reports
  # Ce que partagent les écrans annuels du Reporting : le choix de l'année et
  # les douze mois, ceux à venir compris (affichés en retrait).
  module YearProps
    private

    def year_props
      first = ENV["REPORTS_FIRST_YEAR"].to_i
      { year: year, previous_year: (year - 1 if year > first), next_year: year + 1 }
    end

    def month_props(month)
      date = Date.new(year, month, 1)
      { month: month, label: I18n.l(date, format: "%B").capitalize, upcoming: date > Date.current.end_of_month }
    end

    # Un mois en bande de jours, du 1er au dernier : occupé ou libre, semaine ou
    # week-end (`DayStrip` côté React).
    def days_props(month, occupied)
      date = Date.new(year, month, 1)
      (date..date.end_of_month).map { |day| { busy: occupied.include?(day), weekend: day.on_weekend? } }
    end
  end
end
