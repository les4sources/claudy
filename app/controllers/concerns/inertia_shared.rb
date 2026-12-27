# Les données que chaque écran React reçoit (`usePage().props`), typées dans
# app/frontend/types/inertia.d.ts. Incluses par `InertiaController`, et par un
# contrôleur existant dont une partie des écrans est encore en Slim (la fiche
# séjour, `StaysController#show`).
module InertiaShared
  extend ActiveSupport::Concern

  included do
    inertia_share do
      {
        current_user: current_user && {
          name: current_user.display_name,
          first_name: current_user.display_name.split.first
        }
      }
    end
  end

  private

  # Après un envoi fait depuis React, partir vers un écran encore en Slim ou
  # d'une autre section : une redirection simple lui arriverait en HTML dans une
  # fenêtre d'erreur, il faut un chargement complet.
  def redirect_out(url, notice: nil)
    flash[:notice] = notice if notice
    request.inertia? ? inertia_location(url) : redirect_to(url)
  end
end
