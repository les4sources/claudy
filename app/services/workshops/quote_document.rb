module Workshops
  # Ce que dit le devis d'un stage, figé dans `RetreatQuote#document` : le même
  # contenu que pour une mise au vert, au TUTOIEMENT.
  class QuoteDocument < Retreats::QuoteDocument
    def initialize(selection, billing:)
      super
      @estimate = Estimate.new(selection)
    end

    def to_h = super.merge(client: client.merge(name: client[:name] || @selection.organization))

    private

    def title = [@selection.text("name") || @selection.type, @selection.duration.downcase_first].compact.join(" · ")

    def hours
      starts, ends = hour(@selection.starts), hour(@selection.ends)
      @selection.overnight? ? "Arrivée dès #{starts}, départ à #{ends}" : "De #{starts} à #{ends}"
    end

    def group
      people = "#{@selection.people} #{'personne'.pluralize(@selection.people)}"
      return people unless @selection.overnight?

      [people, "#{@selection.lodging_guests} au gîte", ("#{@selection.tiny_guests} en tiny house" if @selection.tiny_house),
       ("#{@selection.campers} sous tente" if @selection.campers.positive?)].compact.join(", ")
    end

    def lines
      @estimate.lines.map do |line|
        quantity, unit, detail = details(line)
        line_for(line, quantity, unit, detail)
      end
    end

    def details(line)
      nights = @selection.nights
      case line[:key]
      when :full_package then [nights, "nuit", "Le Grand-Duc, les 2 salles et la cuisine professionnelle.\n#{included}"]
      when :full_package_discount then [1, "forfait", "Le Grand-Duc, les 2 salles et la cuisine professionnelle ensemble"]
      when :lodging then [nights, "nuit", "Gîte entier, charges et nettoyage compris"]
      when :tiny then [nights, "nuit", "Un lit double, pour l'animation"]
      when :hall then [1, "forfait", hall_detail]
      when :kitchen then [1, "forfait", "Matériel horeca, à toi du premier au dernier jour"]
      when :camping then [@selection.campers * nights, "nuitée", "#{@selection.campers} pers. pendant #{nights} #{'nuit'.pluralize(nights)}, sanitaires compris"]
      when :linen then [line[:count], "lit", "Draps fournis pour tout le séjour"]
      else wish_detail(line[:wish])
      end
    end

    def hall_detail = "#{@selection.overnight? ? 'Du premier au dernier jour.' : 'Toute la journée.'}\n#{included}"
    def included = "Compris : WiFi ; café, thé et tisanes en libre-service."
  end
end
