# Les écrans de la section Événements (Michael, 2026-12-30) : sortis de
# Paramètres, ils en gardent les formulaires, pas la barre.
module EventsReactScreen
  include SettingsReactScreen

  private

  # L'entrée allumée dans la barre latérale et le titre sur téléphone.
  def set_presenters
    @events_view = true
  end
end
