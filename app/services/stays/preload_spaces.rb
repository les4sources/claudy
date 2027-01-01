module Stays
  # Les espaces des `SpaceBooking` d'une liste de séjours, en une fois : la
  # composition (salle, cuisine) les lit séjour par séjour. À part, parce qu'un
  # `bookable` est polymorphe et qu'un gîte ou un van n'a pas d'espaces.
  # Les `stay_items` et leurs `bookable` sont déjà chargés.
  module PreloadSpaces
    def self.call(stays)
      records = stays.flat_map(&:stay_items).select { |item| item.bookable_type == "SpaceBooking" }.filter_map(&:bookable)
      return if records.empty?

      ActiveRecord::Associations::Preloader.new(records: records, associations: { space_reservations: :space }).call
    end
  end
end
