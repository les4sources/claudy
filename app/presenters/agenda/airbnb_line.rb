# frozen_string_literal: true

module Agenda
  # La ligne « Airbnb » de l'agenda (Michael, 2026-12-27) : ce qu'Airbnb annonce,
  # et si un séjour le porte déjà dans Claudy.
  #
  # Une réservation est ENCODÉE quand une réservation Claudy non annulée tient le
  # même hébergement aux mêmes dates ; DATES DIFFÉRENTES quand une réservation
  # venue d'Airbnb l'y chevauche seulement ; À ENCODER sinon.
  class AirbnbLine
    Entry = Struct.new(:reservation, :status, :booking, keyword_init: true)

    def initialize(first:, last:)
      @first = first.to_date
      @last = last.to_date
    end

    def entries
      @entries ||= reservations.map { |reservation| entry(reservation) }
    end

    # Les hébergements dont Airbnb ne donne plus de nouvelles.
    def silent_lodgings
      @silent_lodgings ||= Lodging.on_airbnb.where.not(airbnb_sync_error: nil).order(:id).to_a
    end

    private

    def reservations
      @reservations ||= AirbnbReservation.between(@first, @last).joins(:lodging).merge(Lodging.on_airbnb)
                                         .preload(lodging: :lodging_rooms).order(:from_date, :lodging_id).to_a
    end

    def entry(reservation)
      held = bookings.select { |booking| holds?(booking, reservation) }
      exact = held.select { |booking| booking.from_date == reservation.from_date && booking.to_date == reservation.to_date }
      if exact.any?
        Entry.new(reservation: reservation, status: :ok, booking: exact.find(&:from_airbnb?) || exact.first)
      elsif (moved = held.find(&:from_airbnb?))
        Entry.new(reservation: reservation, status: :dates, booking: moved)
      else
        Entry.new(reservation: reservation, status: :missing)
      end
    end

    # Le gîte lui-même, ou toutes ses chambres (chambres seules, ou le Grand-Duc
    # quand Airbnb annonce la Hulotte).
    def holds?(booking, reservation)
      return false unless booking.from_date < reservation.to_date && booking.to_date > reservation.from_date
      return true if booking.lodging_id == reservation.lodging_id

      rooms = reservation.lodging.lodging_rooms.map(&:room_id)
      rooms.any? && (rooms - booking.reservations.map(&:room_id)).empty?
    end

    def bookings
      @bookings ||= if reservations.empty?
        []
      else
        Booking.where.not(status: %w[declined canceled])
               .where("from_date < ? AND to_date > ?", reservations.map(&:to_date).max, reservations.map(&:from_date).min)
               .preload(:reservations, :stay).order(:id).to_a
      end
    end
  end
end
