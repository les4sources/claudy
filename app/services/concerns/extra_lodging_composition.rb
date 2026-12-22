# Hébergement d'APPOINT d'un séjour (Michael, 2026-12-22) : la tiny house louée
# en plus du gîte, pour un·e facilitateur·rice. Concern PARTAGÉ par
# `Reservations::Builder` (création) et `Stays::AdminUpdater` (édition).
#
# Il a son propre `Booking` et ses `Reservation`, comme le gîte : le calendrier,
# le veto de disponibilité et les partages de revenus le voient sans rien savoir
# de plus. Il couvre toutes les nuits du séjour. Son prix (`quote.
# extra_lodging_cents`) est extrait de `lodging_only_cents`, jamais ajouté.
module ExtraLodgingComposition
  extend ActiveSupport::Concern

  private

  def persist_extra_lodging!(stay:, draft:, status:, platform:, price_cents:)
    booking = Booking.new(
      extra_lodging_attributes(draft, price_cents).merge(
        email: Customer.normalize_email(draft.email),
        status: status, payment_status: "pending", platform: platform
      )
    )
    booking.booking_type = "lodging"
    booking.generate_token
    booking.save!
    stay.stay_items.create!(bookable: booking)
    rebuild_extra_reservations!(booking)
    booking
  end

  # Ni `status` ni `email` : les changer écrirait au client (cf. AdminUpdater).
  def update_extra_lodging!(booking, draft:, price_cents:)
    booking.update!(extra_lodging_attributes(draft, price_cents))
    rebuild_extra_reservations!(booking)
    booking
  end

  # Une seule personne : le nombre du groupe est sur l'hébergement principal,
  # et `Booking` en exige au moins une.
  def extra_lodging_attributes(draft, price_cents)
    {
      lodging_id: draft.extra_lodging.id,
      from_date: draft.arrival_date, to_date: draft.departure_date,
      firstname: draft.first_name, lastname: draft.last_name, phone: draft.phone,
      group_name: draft.group_name, adults: 1, children: 0,
      price_cents: price_cents, shown_price_cents: price_cents
    }
  end

  def rebuild_extra_reservations!(booking)
    booking.reservations.destroy_all
    booking.lodging.rooms.each do |room|
      (booking.from_date...booking.to_date).each { |date| booking.reservations.create!(room: room, date: date) }
    end
  end
end
