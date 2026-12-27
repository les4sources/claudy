# Les données que chaque écran React reçoit (`usePage().props`), typées dans
# app/frontend/types/inertia.d.ts.
module InertiaShared
  extend ActiveSupport::Concern

  included do
    inertia_share do
      {
        current_user: current_user && {
          name: current_user.display_name,
          first_name: current_user.display_name.split.first
        },
        # Un bloc : une visite partielle (`only`) ne recalcule pas la coquille.
        # `view_context` et non `helpers`, qui a pu être pris avant que l'action
        # ait posé ses drapeaux de section (`@settings_view`…).
        shell: -> { current_user && Shell::Props.new(view: view_context).to_h }
      }
    end
  end

  private

  # Après un envoi fait depuis React, partir vers une page qui n'est pas un
  # écran React (à imprimer, publique, un fichier) : il faut un chargement complet.
  def redirect_out(url, notice: nil)
    flash[:notice] = notice if notice
    request.inertia? ? inertia_location(url) : redirect_to(url)
  end
end
