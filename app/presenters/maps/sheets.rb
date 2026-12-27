module Maps
  # Les fiches ouvertes depuis la carte : une classe par sorte d'objet, `kind`
  # dit à l'écran laquelle afficher (`components/map/sheets/SheetHost`).
  module Sheets
    def self.for(record, view:)
      return Plant.new(record, view: view) if record.is_a?(::Plant)
      return Plant.new(record.plant, view: view) if record.plant_point? && record.plant
      return Feature.new(record, view: view) if record.new_record? && record.feature_kind != "observation" && !record.bioindicator_point?
      return Comment.new(record, view: view) if record.comment_point?
      return Observation.new(record, view: view) if record.observation_point?
      return Bioindicator.new(record, view: view) if record.bioindicator_point?

      Feature.new(record, view: view)
    end
  end
end
