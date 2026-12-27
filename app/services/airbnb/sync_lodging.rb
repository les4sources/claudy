module Airbnb
  # Recopie ici les réservations qu'Airbnb annonce pour un hébergement.
  #
  # Airbnb retire du flux les séjours passés : on les garde. Une réservation À
  # VENIR qui n'y est plus a été annulée : elle part. Si Airbnb ne répond pas,
  # rien ne bouge, et l'erreur s'affiche dans Paramètres › Hébergements et sur
  # l'agenda.
  class SyncLodging
    def initialize(lodging)
      @lodging = lodging
    end

    def run
      url = @lodging.airbnb_ical_url
      return false if url.nil?

      events = Feed.new(url).events.uniq(&:external_id)
      Lodging.transaction do
        # Le verrou relit la fiche : deux passages ne se croisent pas, et un lien
        # changé pendant la lecture rend celle-ci caduque.
        @lodging.lock!
        next false unless @lodging.airbnb_ical_url == url

        store(events)
        @lodging.update_columns(airbnb_checked_at: Time.current, airbnb_synced_at: Time.current, airbnb_sync_error: nil)
        true
      end
    rescue Feed::Error => e
      Lodging.where(id: @lodging.id, airbnb_ical_url: url)
             .update_all(airbnb_checked_at: Time.current, airbnb_sync_error: e.message)
      false
    end

    private

    def store(events)
      known = @lodging.airbnb_reservations.index_by(&:external_id)
      events.each do |event|
        reservation = known[event.external_id] || @lodging.airbnb_reservations.new(external_id: event.external_id)
        reservation.update!(event.to_h.except(:external_id))
      end
      @lodging.airbnb_reservations.where("from_date > ?", Date.current)
              .where.not(external_id: events.map(&:external_id)).delete_all
    end
  end
end
