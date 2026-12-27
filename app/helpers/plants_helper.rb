# Les plantes nourricières de la carte (epic #348, phase 7).
module PlantsHelper
  # « 24,50 » : le prix d'achat tel qu'on le tape, sans symbole.
  def plant_price_in_euros(plant)
    return if plant.purchase_price_cents.nil?

    number_with_precision(plant.purchase_price_cents / 100.0, precision: 2, separator: ",", delimiter: "")
  end

  # Où mène une plante depuis les pages annexes (récoltes, liste, espèce) : son
  # point sur la carte si elle est placée, sinon sa fiche ouverte sur la carte.
  def plant_on_map_path(plant)
    plant.map_feature_id ? map_path(feature: plant.map_feature_id) : map_path(plant: plant.id)
  end
end
