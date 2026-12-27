# « 1er décembre », jamais « 1 décembre » : le premier du mois se dit et s'écrit
# à l'ordinal en français. Réglé ici pour toutes les dates passées par `l`
# (écrans, emails, PDF), au lieu de chaque présentateur. Seul un jour sans zéro
# suivi du nom de son mois est touché ; « 01/12 » reste tel quel.
module FrenchFirstOfMonth
  DAY_AND_MONTH = /%(?:-d|e)(?= %-?[Bb])/

  def localize(locale, object, format = :default, options = {})
    return super unless locale.to_s.start_with?("fr") && object.respond_to?(:day) && object.day == 1

    if format.is_a?(Symbol)
      type = object.respond_to?(:sec) ? "time" : "date"
      found = I18n.t(:"#{type}.formats.#{format}", locale: locale, default: "")
      format = found if found.is_a?(String) && found.present?
    end
    format = format.gsub(DAY_AND_MONTH, "1er") if format.is_a?(String)
    super
  end
end

I18n::Backend::Simple.prepend(FrenchFirstOfMonth)
