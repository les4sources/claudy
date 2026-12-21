# Écrans React de la nouvelle interface (Inertia, 2026-12-15).
# La règle d'ensemble est dans docs/ecrans-react.md.
InertiaRails.configure do |config|
  # Version des assets : quand elle change (déploiement), un navigateur resté
  # ouvert sur un écran React recharge la page entière au clic suivant au lieu
  # de garder l'ancien JavaScript. En production, calculée une fois au
  # démarrage (les sources sont déjà là quand Hatchbox redémarre) ; en
  # développement, à chaque requête.
  boot_digest = Rails.env.production? ? ViteRuby.digest : nil
  config.version = -> { boot_digest || ViteRuby.digest }

  # Attendu par le client Inertia 3 (@inertiajs/react 3).
  config.use_script_element_for_initial_page = true
  config.use_data_inertia_head_attribute = true
  config.always_include_errors_hash = true

  # Les messages flash qui passent aux écrans React (`page.flash`, composant
  # `Flash`) : les mêmes que `layouts/components/messages`.
  config.flash_keys = %i[notice info alert]

  # Le cookie XSRF-TOKEN (lu par le client Inertia pour ses requêtes) n'est
  # réécrit que s'il manque ou ne vaut plus rien : pas de Set-Cookie sur chaque
  # page de l'ancienne interface.
  config.xsrf_cookie_refresh = :lazy

  # Ruby écrit en snake_case, TypeScript lit en camelCase : `day_choices` côté
  # contrôleur arrive en `dayChoices` dans la page React. Les données
  # partagées (`inertia_share`) passent par la même règle.
  config.prop_transformer = lambda do |props:|
    props.deep_transform_keys { |key| key.to_s.camelize(:lower) }
  end
end
