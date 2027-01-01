# Lire ce qu'une personne a tapé : un montant, un nombre, une date, un mois.
#
# Une seule règle pour tout Claudy (2027-01-02). Chaque écran avait la sienne,
# et la plupart coupaient en silence au premier caractère inconnu : « 1 234,56 »
# recopié d'une facture devenait 1,00 €.
#
# Tout ce qui est vide ou illisible rend nil : c'est à l'appelant de dire si
# c'est une erreur, un zéro ou « pas de changement ».
module FormInput
  # L'euro et toutes les espaces, insécables et fines comprises.
  IGNORED = /[[:space:]€]|eur(?:os?)?\z/i
  NUMBER = /\A-?(?:\d+\.?\d*|\.\d+)\z/

  module_function

  # « 1 234,56 € », « 1.234,56 », « 1,234.56 » et « 1234.56 » → 1234.56.
  # Un seul séparateur, présent une seule fois, est toujours une décimale.
  def decimal(raw)
    return raw.to_d if raw.is_a?(Numeric)

    text = raw.to_s.strip.gsub(IGNORED, "")
    decimal_mark = text[/[.,](?=[^.,]*\z)/]
    thousands = { "," => ".", "." => "," }[decimal_mark]
    # « 1.234,56 » : la virgule décide. « 1.234.567 » : que des milliers.
    text = text.delete(thousands) if thousands
    text = decimal_mark && text.count(decimal_mark) > 1 ? text.delete(decimal_mark) : text.tr(",", ".")

    text.to_d if text.match?(NUMBER)
  end

  # Des euros tapés aux centimes enregistrés.
  def cents(raw)
    value = decimal(raw)
    value && (value * 100).round.to_i
  end

  # Là où un montant négatif n'a pas de sens : il est illisible, comme « abc ».
  def positive_cents(raw)
    value = cents(raw)
    value unless value&.negative?
  end

  def date(raw)
    return raw if raw.instance_of?(Date)
    return nil if raw.blank?

    Date.parse(raw.to_s)
  rescue ArgumentError
    nil
  end

  # « AAAA-MM » → le premier du mois.
  def month(raw)
    return raw.beginning_of_month if raw.is_a?(Date)

    Date.strptime(raw.to_s, "%Y-%m").beginning_of_month
  rescue ArgumentError
    nil
  end
end
