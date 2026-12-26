module Workshops
  # La cuisine pro partagée le vendredi (Michael, 2026-12-26) : Tranches de Vie
  # l'occupe en journée, un stage qui arrive ce jour-là la prend dès 18h. Un
  # client interne (`Customer#internal`) ne bloque donc pas la SOIRÉE du vendredi
  # pour un stage ; tout autre groupe la bloque, et le reste du temps rien ne change.
  module FridayKitchen
    CATEGORY = "workshop_retreat".freeze

    module_function

    # Cette réservation est-elle une soirée de stage que la règle concerne ?
    def applies?(category:, space:, date:, duration:)
      category == CATEGORY && duration == "evening" && date.friday? && kitchen?(space)
    end

    def kitchen?(space)
      space.code == SpaceComposition::SPACE_CODES_BY_KEY[Catalog::KITCHEN] ||
        SpaceComposition::SPACE_NAMES_BY_KEY[Catalog::KITCHEN].include?(space.name)
    end

    # Retire d'une liste de `SpaceReservation` celles des clients internes.
    def without_internal(reservations)
      internal = StayItem.joins(stay: :customer).where(bookable_type: "SpaceBooking", customers: { internal: true }).select(:bookable_id)
      reservations.where.not(space_booking_id: internal)
    end
  end
end
