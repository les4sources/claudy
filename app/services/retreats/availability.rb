module Retreats
  # Les jours pris des gîtes, de la tiny house et des salles sur la période que
  # montre le calendrier du formulaire. Mêmes règles que les vetos qui font foi
  # à l'enregistrement : `Lodging#available_between?` (nuits réservées, jours
  # d'indisponibilité pleins, départ compris) et `Space#available_on?`.
  #
  # Une seule lecture en base pour toute la période : la page change de formule
  # et de mois sans rappeler le serveur.
  class Availability
    include SpaceComposition

    HORIZON = 18.months

    attr_reader :from, :to

    def initialize(from: Date.current + 1, to: Date.current.end_of_month + HORIZON)
      @from = from
      @to = to
    end

    def nights(lodging)
      @nights ||= {}
      @nights[lodging.id] ||= Reservation.joins(:booking)
        .where(date: from..to, room_id: lodging.rooms.pluck(:id), bookings: { status: Stay::BLOCKING_STATUSES })
        .distinct.pluck(:date).sort
    end

    def closed(lodging)
      @closed ||= {}
      @closed[lodging.id] ||= lodging.unavailabilities.where(date: from..to).distinct.pluck(:date).sort
    end

    # « Les 2 salles » : un jour est pris dès que l'une des deux l'est.
    def hall_days(key)
      Catalog.hall_spaces(key).flat_map { |space_key| space_days(space_key) }.uniq.sort
    end

    # Les vendredis où la cuisine, prise en journée par un client interne, est
    # libre le soir pour un stage qui arrive (`Workshops::FridayKitchen`).
    def kitchen_friday_evenings
      @kitchen_friday_evenings ||= begin
        kitchen = space_for_key(Workshops::Catalog::KITCHEN)
        fridays = hall_days(Workshops::Catalog::KITCHEN).select(&:friday?)
        fridays - (kitchen ? full_days(kitchen, sharing: true) : [])
      end
    end

    def lodging_free?(lodging, arrival, nights_count)
      departure = arrival + nights_count
      (nights(lodging) & (arrival...departure).to_a).empty? && (closed(lodging) & (arrival..departure).to_a).empty?
    end

    def hall_free?(key, days) = (hall_days(key) & days).empty?

    private

    def space_days(key)
      @space_days ||= {}
      @space_days[key] ||= begin
        space = space_for_key(key)
        space ? full_days(space) : []
      end
    end

    def full_days(space, sharing: false)
      reservations = SpaceReservation.joins(:space_booking)
        .where(date: from..to, space_id: space.id, space_bookings: { status: Stay::BLOCKING_STATUSES })
      reservations = Workshops::FridayKitchen.without_internal(reservations) if sharing
      reservations.group(:date).count.select { |_date, count| count >= space.capacity }.keys
    end
  end
end
