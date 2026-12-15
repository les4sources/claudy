# Écrans React (Inertia, 2026-12-15) : ce que la mise en page leur ajoute.
module ReactScreensHelper
  # Préambule du Fast Refresh de React, seulement quand `bin/vite dev` tourne
  # (rien en test ni en production). `vite_react_refresh_tag` de vite_rails
  # 3.11 appelle une méthode que le vite_ruby épinglé (3.2.x, voir Gemfile)
  # n'a pas encore : on lit directement celle qu'il a.
  def react_refresh_preamble_tag
    ViteRuby.instance.manifest.react_refresh_preamble&.html_safe
  end
end
