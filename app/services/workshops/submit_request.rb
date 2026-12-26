module Workshops
  # Enregistre une demande de stage : le même déroulé que les mises au vert
  # (`Retreats::SubmitRequest`), seule la note interne change.
  class SubmitRequest < Retreats::SubmitRequest
    private

    def tu? = true

    def kind = "workshop"

    def note
      [
        "Stage ou formation : #{[@selection.type, @selection.text('name')].compact.join(' · ')}",
        "Durée : #{@selection.duration}, #{hour(@selection.starts)} → #{hour(@selection.ends)}",
        quote_note, dates_note,
        ("Organisé en tant que : #{@selection.organizer_type}" if @selection.organizer_type),
        group_note, children_note, hall_note, kitchen_note,
        ("Repas : #{@selection.catering}" if @selection.catering),
        ("Navette depuis la gare d'Yvoir souhaitée" if @selection.shuttle?),
        ("Revient chaque année : #{@selection.recurring}" if @selection.recurring),
        ("Leur projet : #{@selection.text('project').truncate(4_000)}" if @selection.text("project"))
      ].compact.join("\n")
    end

    def group_note
      selection = @selection
      home = selection.people - selection.sleepers - selection.campers
      nights = (["#{selection.lodging_guests} au gîte", ("#{selection.tiny_guests} dans la tiny house" if selection.tiny_house),
                 ("#{selection.campers} sous tente" if selection.campers.positive?),
                 ("#{home} qui ne dorment pas sur place" if home.positive?)] if selection.overnight?)
      ["#{selection.people} #{'personne'.pluralize(selection.people)}",
       ("dont #{selection.leaders} pour l'animation" if selection.leaders.positive?), *nights].compact.join(", ")
    end

    def children_note
      return if @selection.children.zero?

      ages = @selection.text("children_ages")
      "Enfants ou ados : #{@selection.children}#{" (#{ages.truncate(200)})" if ages}"
    end

    def hall_note
      parts = [*@selection.setups, ("utilisée aussi en soirée" if @selection.evenings?)].compact
      "Salle : #{parts.join(', ')}" if parts.any?
    end

    def kitchen_note
      "Cuisine pro : à partir de 18h le vendredi, occupée en journée" if @selection.kitchen? && @selection.kitchen_from_evening?
    end
  end
end
