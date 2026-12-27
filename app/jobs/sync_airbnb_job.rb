# Relit les calendriers Airbnb des hébergements qui en ont un (Michael,
# 2026-12-27).
#
# Deux déclencheurs : l'ouverture de l'agenda, quand la dernière lecture a plus
# de `STALE_AFTER` (`request!`, en arrière-plan : la page n'attend pas Airbnb),
# et la tâche rake `airbnb:sync` pour le cron de Hatchbox.
class SyncAirbnbJob < ApplicationJob
  queue_as :default

  STALE_AFTER = 30.minutes

  # Réserve la lecture d'un seul geste SQL : dix agendas ouverts en même temps
  # ne lancent qu'un passage.
  def self.request!
    stale = Lodging.on_airbnb.where("airbnb_checked_at IS NULL OR airbnb_checked_at < ?", STALE_AFTER.ago)
    ids = stale.ids
    return false if ids.empty? || stale.where(id: ids).update_all(airbnb_checked_at: Time.current).zero?

    perform_later(ids)
    true
  end

  # Le nombre d'hébergements relus sans erreur.
  def perform(ids = nil)
    lodgings = Lodging.on_airbnb
    lodgings = lodgings.where(id: ids) if ids
    lodgings.to_a.count { |lodging| Airbnb::SyncLodging.new(lodging).run }
  end
end
