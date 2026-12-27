# Ce que partagent les pages React de la carte (carnet, récoltes, plantes,
# espèces, biodiversité). À inclure dans un contrôleur qui hérite
# d'`InertiaController`.
module MapReactScreen
  private

  # Les onglets de la section « Carte » et l'entrée allumée dans la barre
  # latérale ne se lisent que de ce drapeau. La carte et le relief, eux, prennent
  # tout l'écran (`@map_view`).
  def set_presenters
    @map_pages_view = true
  end
end
