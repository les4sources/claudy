# Parent de TOUT contrôleur qui rend un écran React (Inertia, 2026-12-15).
#
# Il hérite de BaseController : Devise, cloisonnement des porteurs, rôles
# d'accès (`access_section`) et PaperTrail s'appliquent comme partout. Un écran
# React se rend avec `render inertia: { … }` ; la page vit dans
# `app/frontend/pages/<controller_path>/<action>.tsx`. Voir docs/ecrans-react.md.
#
# Les données partagées (`InertiaShared`) arrivent dans chaque page
# (`usePage().props`) ; leur type est dans app/frontend/types/inertia.d.ts.
class InertiaController < BaseController
  include InertiaShared

  private

  # Appelé par `BaseController#render` pour la barre de l'ancienne interface ;
  # un écran React vit dans la coquille de la nouvelle, qui n'en a pas besoin.
  def set_presenters; end
end
