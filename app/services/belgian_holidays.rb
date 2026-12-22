# Les jours fériés légaux belges, calculés (Pâques et ses fêtes mobiles
# comprises) : de quoi compter des heures ouvrées sans table à tenir à jour.
module BelgianHolidays
  FIXED = [[1, 1], [5, 1], [7, 21], [8, 15], [11, 1], [11, 11], [12, 25]].freeze

  module_function

  def holiday?(date)
    return true if FIXED.include?([date.month, date.day])

    # Lundi de Pâques, Ascension, lundi de Pentecôte.
    [1, 39, 50].include?((date - easter(date.year)).to_i)
  end

  def working_day?(date) = date.on_weekday? && !holiday?(date)

  # Dimanche de Pâques, calendrier grégorien (algorithme de Meeus).
  def easter(year)
    a = year % 19
    b, c = year.divmod(100)
    d, e = b.divmod(4)
    g = (8 * b + 13) / 25
    h = (19 * a + b - d - g + 15) % 30
    i, k = c.divmod(4)
    l = (32 + 2 * e + 2 * i - h - k) % 7
    m = (a + 11 * h + 22 * l) / 451
    month, day = (h + l - 7 * m + 114).divmod(31)
    Date.new(year, month, day + 1)
  end
end
