# Parent de TOUT contrôleur qui rend un écran React (Inertia, 2026-12-15).
#
# Il hérite de BaseController : Devise, cloisonnement des porteurs, rôles
# d'accès (`access_section`) et PaperTrail s'appliquent comme partout. Un écran
# React se rend avec `render inertia: { … }` ; la page vit dans
# `app/frontend/pages/<controller_path>/<action>.tsx`. Voir docs/ecrans-react.md.
#
# Les données partagées ci-dessous arrivent dans chaque page
# (`usePage().props`) ; leur type est dans app/frontend/types/inertia.d.ts.
class InertiaController < BaseController
  inertia_share do
    {
      current_user: current_user && {
        name: current_user.display_name,
        first_name: current_user.display_name.split.first
      }
    }
  end

  private

  # Les choix d'une liste cherchable (`SearchableSelect`) : `[{ value:, label: }]`.
  # `label` est un attribut, ou un bloc pour composer le libellé.
  #   select_options(GeneralAccount.ordered) { |a| a.to_s }
  #   select_options(Space.all, label: :name)
  def select_options(records, value: :id, label: :to_s, &block)
    records.map do |record|
      { value: record.public_send(value).to_s, label: (block ? block.call(record) : record.public_send(label)).to_s }
    end
  end

  # Appelé par `BaseController#render` pour la barre de l'ancienne interface ;
  # un écran React vit dans la coquille de la nouvelle, qui n'en a pas besoin.
  def set_presenters; end
end
