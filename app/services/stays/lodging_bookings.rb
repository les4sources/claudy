module Stays
  # Les occupations d'hébergement d'un séjour (Michael, 2026-12-22) : le gîte,
  # et en plus, quand le groupe vient avec un·e facilitateur·rice, la tiny house.
  #
  # Le formulaire porte UNE occupation principale (issue #138). La seule autre
  # qu'il connaît est l'hébergement d'APPOINT : hors des trois gîtes du site
  # (`Pricing::Catalog.site_lodging?`), sur des nuits communes avec le gîte. Tout
  # autre Booking est un reste d'historique ou de fusion, que l'édition détache
  # (séjour #1438) : un appoint qui ne recoupe pas les dates du gîte en est un.
  class LodgingBookings
    def self.for(stay)
      new(stay.stay_items.where(bookable_type: "Booking").order(:id).filter_map(&:bookable))
    end

    def initialize(bookings)
      @bookings = bookings.sort_by(&:id)
    end

    # Un gîte du site l'emporte, puis n'importe quel hébergement, puis le plus
    # ancien Booking (chambres seules sans gîte de l'historique).
    def main
      return @main if defined?(@main)

      @main = @bookings.find { |b| site?(b) } || @bookings.find(&:lodging) || @bookings.first
    end

    def extra
      return @extra if defined?(@extra)

      @extra = main&.lodging && @bookings.find { |b| extra?(b) }
    end

    private

    def extra?(booking)
      booking != main && booking.lodging.present? && booking.lodging_id != main.lodging_id &&
        !site?(booking) && booking.from_date < main.to_date && main.from_date < booking.to_date
    end

    def site?(booking)
      booking.lodging.present? && Pricing::Catalog.site_lodging?(booking.lodging.name)
    end
  end
end
