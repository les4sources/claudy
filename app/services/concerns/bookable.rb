module Bookable
  extend ActiveSupport::Concern

  private

  def any_people?
    @booking.adults > 0
  end

  # Statuts qui posent le veto (Michael 2026-09-08) : `Stay::BLOCKING_STATUSES`,
  # soit `confirmed` ET `pre_confirmed`. Ce concern est le veto du canal Booking
  # historique — il doit voir exactement la même occupation que
  # `Lodging#available_between?`, sans quoi les deux chemins se contrediraient.
  def available?(rooms)
    rooms.each do |room|
      if @booking.booking_type == "rooms"
        # Maison Communautaire
        # Not available if lodging reservations for the same date range
        if room.reservations
            .includes(:booking)
            .where(date: (@booking.from_date)..(@booking.to_date - 1.day), booking: { status: Stay::BLOCKING_STATUSES, deleted_at: nil })
            .where.not(booking: { lodging_id: nil })
            .any?
          set_error_message("Cet hébergement n'est pas disponible à cette date.")
          return false
        end
      else
        # Gite
        # Not available if any reservations for the same date range.
        # Requête directe déjà en NUITS : `from..(to-1.day)` couvre les nuits du
        # séjour (le jour de départ n'est pas occupé) — sémantique correcte, inchangée.
        # `available_between?` attend en revanche une FENÊTRE DE SÉJOUR `[from, to)`
        # (contrat issue #94) et retranche lui-même le jour de départ : on lui passe
        # donc `to_date` NON décrémenté (sinon double soustraction → dernière nuit ignorée).
        if room.reservations
            .includes(:booking)
            .where(date: (@booking.from_date)..(@booking.to_date - 1.day), booking: { status: Stay::BLOCKING_STATUSES, deleted_at: nil })
            .any? || !@booking.lodging.available_between?(@booking.from_date, @booking.to_date)
          set_error_message("Cet hébergement n'est pas disponible à cette date.")
          return false
        end
      end
    end
  end

  def build_reservations(rooms)
    rooms.each do |room|
      (@booking.from_date..(@booking.to_date - 1.day)).each do |date|
        @booking.reservations.build(
          room: room,
          date: date
        )
      end
    end
  end

  def get_rooms
    case @booking.booking_type
    when "lodging"
      @booking.lodging.rooms
    when "rooms"
      Room.where(id: @booking.room_ids&.compact_blank)
    else
      set_error_message(
        "Le type de réservation n'a pas pu être défini correctement."
      )
      nil
    end
  rescue
    set_error_message("Merci de vérifier si vous avez sélectionné un type d'hébergement.")
  end

  def notify_admin_on_create
    AdminMailer.booking_request(@booking).deliver_now
  end

  def notify_customer_on_create
    return if !@booking.email.present?
    if @booking.from_web?
      BookingMailer.booking_request(@booking).deliver_now
    elsif @booking.from_airbnb? || @booking.from_bookingdotcom?
      # no notification
    else
      if @booking.confirmed?
        BookingMailer.booking_confirmed(@booking).deliver_now
      elsif @booking.pending?
        BookingMailer.booking_request(@booking).deliver_now
      end
    end
  end

  def set_invoice_status
    if @booking.invoice_wanted == "1"
      @booking.invoice_status = "requested"
    end
  end

  def set_tier
    if @booking.booking_type == "lodging"
      @booking.tier = @booking.tier_lodgings
    else
      @booking.tier = @booking.tier_rooms
    end
  end

  def terms_approved?
    if @booking.terms_approval != "1"
      set_error_message(
        "Merci d'accepter nos conditions générales de réservation. Il s'agit de la case à cocher au bas du formulaire."
      )
      return false
    end
    return true
  end

  def unset_lodging_id
    @booking.lodging_id = nil
  end

  def booking_params(params)
    params
      .require(:booking)
      .permit(
        :adults,
        :bedsheets,
        :booking_type,
        :children,
        :babies,
        :departure_time,
        :email,
        :estimated_arrival,
        :firstname,
        :from_date,
        :group_name,
        :invoice_status,
        :lastname,
        :lodging_id,
        :newsletter_subscription,
        :notes,
        :option_babysitting,
        :option_bread,
        :option_discgolf,
        :option_partyhall,
        :option_pizza_party,
        :payment_method,
        :payment_status,
        :platform,
        :phone,
        :price,
        :public_notes,
        :shown_price_cents,
        :status,
        :tier_lodgings,
        :tier_rooms,
        :to_date,
        :towels,
        :wifi,
        room_ids: []
      )
      # NB (epic #26, Phase 3) : `payments_attributes` a été RETIRÉ de la liste
      # permise. Aucun formulaire admin ne soumet de paiement niché (l'écran
      # d'édition legacy Booking a été retiré — issue #99), et un Payment
      # niché serait sauvé DANS @booking.save! — donc AVANT Stays::EnsureForBooking —
      # d'où un Payment sans stay_id (trou exploitable par requête forgée/API, et
      # bloquant en Phase 4 où stay_id devient requis). Les paiements admin passent
      # par la fiche du séjour (StayPaymentsController), qui le rattache.
  end

  def public_booking_params(params)
    params
      .require(:booking)
      .permit(
        :adults,
        :booking_type,
        :children,
        :babies,
        :comments,
        :estimated_arrival,
        :email,
        :firstname,
        :from_date,
        :invoice_wanted,
        :lastname,
        :lodging_id,
        :newsletter_subscription,
        :option_babysitting,
        :option_bread,
        :option_discgolf,
        :option_partyhall,
        :option_pizza_party,
        :payment_method,
        :phone,
        :shown_price_cents,
        :terms_approval,
        :tier_lodgings,
        :tier_rooms,
        :to_date,
        room_ids: []
      )
  end
end
