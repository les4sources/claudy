# L'activité récente (PublicActivity) est signée par le compte qui agit.
#
# Hors d'une requête (tâche planifiée, console) il n'y a pas de contrôleur, et
# certains contrôleurs n'ont pas de compte connecté : `try` rend alors nil, sans
# avaler une vraie erreur comme le faisait `rescue nil`.
module TrackedByCurrentUser
  extend ActiveSupport::Concern

  included do
    include PublicActivity::Model
    tracked owner: ->(controller, _record) { controller.try(:current_user) }
  end
end
