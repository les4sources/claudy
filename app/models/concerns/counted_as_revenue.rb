# Ce qu'une réservation (hébergement ou espace) apporte VRAIMENT au chiffre
# d'affaires (Michael, 2026-12-29).
#
# Un séjour offert porte un prix imposé de 0 €, mais ses réservations gardent
# leur tarif : les créneaux de cuisine de Tranches de Vie comptaient ainsi 110 €
# chacun dans le Reporting, alors que personne ne les paie. Tout total de
# recettes qui additionne `price_cents` passe donc par `earning`.
#
# L'occupation, elle, ne passe PAS par ici : un lieu prêté est un lieu occupé.
# Les repas non plus : un séjour repris à 0 € peut porter des repas facturés à
# part (`Kitchen::RecordPastMeals`).
module CountedAsRevenue
  extend ActiveSupport::Concern

  included do
    scope :earning, lambda {
      offered = StayItem.where(bookable_type: name, stay_id: Stay.where(price_override_cents: 0).select(:id))
      where.not(id: offered.select(:bookable_id))
    }
  end
end
