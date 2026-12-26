module Workshops
  # Le devis d'un stage : celui des mises au vert, dans sa propre série (ST-…).
  class SaveQuote < Retreats::SaveQuote
    private

    def tu? = true

    def attributes(draft) = super.merge(kind: "workshop", organization: @selection.organization)
    def document(draft) = QuoteDocument.new(@selection, billing: draft)
  end
end
