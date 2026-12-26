# Les bandes d'un séjour sur l'agenda React (`Agenda::PageProps`), après un
# `get "/"`. Une bande coupée par la semaine compte pour deux.
module AgendaRibbons
  def agenda_ribbons = inertia.props[:weeks].flat_map { |week| week["ribbons"] }
  def agenda_ribbons_of(stay) = agenda_ribbons.select { |ribbon| ribbon.dig("stay", "id") == stay.id }
end

RSpec.configure { |config| config.include AgendaRibbons, type: :request }
