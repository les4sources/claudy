module Maps
  # Les fiches ouvertes depuis la carte : une classe par sorte d'objet, `kind`
  # dit à l'écran laquelle afficher (`components/map/sheets/SheetHost`).
  module Sheets
    def self.for(record, view:)
      return Observation.new(record, view: view) if record.observation_point?
      return Comment.new(record, view: view) if record.comment_point? && record.persisted?

      Feature.new(record, view: view)
    end
  end
end
