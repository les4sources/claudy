# Les données que chaque écran React reçoit (`usePage().props`), typées dans
# app/frontend/types/inertia.d.ts. Incluses par `InertiaController`, et par un
# contrôleur existant dont une seule action passe en React (la section du
# Guide, `Guide::ChaptersController#show`).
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
end
