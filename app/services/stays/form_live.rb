module Stays
  # Ce que le formulaire d'un séjour redemande à chaque changement, sans rien
  # enregistrer : quels gîtes sont libres nuit par nuit, et le devis. Même
  # brouillon et même barème (`PricingModel`) que l'enregistrement.
  class FormLive
    def self.lodgings
      names = Pricing::Catalog::LODGING_RATES.keys
      Lodging.where(name: names).includes(:rooms).sort_by { |lodging| names.index(lodging.name) || 99 }
    end

    # Les nuits [arrivée, départ) : on ne dort pas la nuit du départ.
    def self.nights(draft)
      from, to = draft.arrival_date, draft.departure_date
      from && to && to > from ? (from...to).to_a : []
    end

    # Les jours, départ INCLUS : une salle se loue à la journée (epic #234).
    def self.days(draft)
      from, to = draft.arrival_date, draft.departure_date
      from && to && to >= from ? (from..to).to_a : []
    end

    # `stay` : le séjour modifié, dont les propres réservations ne comptent pas
    # comme une occupation. nil à la création.
    def initialize(draft:, stay: nil, lodgings: self.class.lodgings)
      @draft = draft
      @stay = stay if stay&.persisted?
      @lodgings = lodgings
    end

    def to_h
      { arrival_date: draft.arrival_date&.iso8601, departure_date: draft.departure_date&.iso8601,
        free_nights: free_nights, rooms_free: rooms_free, quote: quote }
    end

    # { gîte => [libre ?, par nuit] }. Même veto que le funnel public.
    def free_nights
      nights = self.class.nights(draft)
      return {} if nights.empty?

      lodgings.to_h do |lodging|
        taken = reservations(lodging.rooms.map(&:id)).where(date: nights.first..nights.last).pluck(:date).to_set
        taken |= lodging.unavailabilities.where(date: nights.first..nights.last).pluck(:date)
        [lodging.id, nights.map { |night| taken.exclude?(night) }]
      end
    end

    # Chambres seules : les chambres cochées sont-elles libres ? nil quand il
    # n'y a rien à vérifier.
    def rooms_free
      from, to = draft.arrival_date, draft.departure_date
      return unless draft.rooms_mode? && from && to && to >= from

      lodging = lodgings.find { |candidate| candidate.id == draft.lodging_id.to_i }
      ids = Array(lodging&.rooms).map(&:id) & draft.room_ids
      return if ids.empty?

      reservations(ids).where(date: from..[to - 1, from].max).none? && lodging.unavailabilities.where(date: from..to).none?
    end

    def quote
      quote = draft.quote
      quote && { total_cents: quote.total_cents, deposit_cents: quote.deposit_cents, lines: quote.breakdown }
    rescue StandardError
      nil
    end

    private

    attr_reader :draft, :stay, :lodgings

    def reservations(room_ids)
      Reservation.joins(:booking).where(room_id: room_ids, bookings: { status: Stay::BLOCKING_STATUSES })
                 .where.not(bookings: { id: own_booking_ids })
    end

    def own_booking_ids
      @own_booking_ids ||= stay ? stay.stay_items.where(bookable_type: "Booking").pluck(:bookable_id) : []
    end
  end
end
