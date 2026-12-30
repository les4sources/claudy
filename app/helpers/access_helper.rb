# Rôles d'accès dans les vues (cf. `Access`, `AccessControl`) : n'afficher que
# ce que le compte connecté peut ouvrir. Le contrôle qui compte reste celui des
# contrôleurs ; ici on évite seulement de montrer une porte fermée.
module AccessHelper
  def section_readable?(section) = access_user&.can_read?(section) || false

  def section_writable?(section) = access_user&.can_write?(section) || false

  # Le Guide : un compte restreint à ses activités l'ouvre dès qu'un chapitre
  # est ouvert aux porteurs (`User#guide_roles`) ; il n'y écrit jamais.
  def guide_readable?
    user = access_user
    return false if user.nil?
    return GuideChapter.readable_by(user).exists? if user.restricted_to_experiences?

    user.can_read?(:guide)
  end

  # La carte en lecture seule (Kid) : le serveur refuse de toute façon l'écriture,
  # ici on évite seulement de la proposer.
  def map_editable? = section_writable?(:map)

  # Un lien, pour qui ne lit que la comptabilité d'une structure : `nil` quand
  # son écran lui est fermé (`open_to_entity_readers`). Tout autre compte garde
  # le lien tel quel.
  def entity_open_path(path)
    return path if path.nil? || !entity_reading?

    route = Rails.application.routes.recognize_path(path)
    screen = "#{route[:controller]}_controller".camelize.constantize
    path if screen.entity_reader_actions.include?(route[:action])
  rescue ActionController::RoutingError
    nil
  end

  # `entity_reader?` vient du contrôleur ; hors contrôleur, personne ne l'est.
  def entity_reading? = respond_to?(:entity_reader?) && entity_reader?

  private

  # Hors requête authentifiable (previews Lookbook, rendus hors contrôleur), pas
  # de Warden : personne n'est connecté, rien ne s'affiche.
  def access_user
    current_user if request&.env&.key?("warden")
  end
end
