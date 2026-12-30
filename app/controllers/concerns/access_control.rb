# Contrôle des rôles d'accès (Michael, 2026-10-09), cf. `Access`.
#
# Chaque contrôleur déclare la section qu'il sert :
#
#   access_section :events
#   access_section :calendar, only: %i[calendar day]
#   access_section %i[situation accounting], only: :show  # l'une OU l'autre
#
# Sans déclaration, la section est `:full` : réservée aux Sourciers. Un rôle
# en lecture seule n'a que les requêtes GET ; toute écriture lui est refusée.
#
# Un compte « Restreint à ses activités » (porteur externe) n'est pas concerné :
# sa propre liste blanche (`BaseController::RESTRICTED_ALLOWLIST`) est plus
# étroite que n'importe quel rôle et passe avant.
module AccessControl
  extend ActiveSupport::Concern

  NO_ACCESS = "Vous n'avez pas accès à cette section.".freeze
  READ_ONLY = "Lecture seule : vous ne pouvez rien modifier ici.".freeze

  included do
    class_attribute :access_sections, instance_writer: false, default: {}
    class_attribute :entity_reader_actions, instance_writer: false, default: []
    before_action :authorize_access!
    around_action :within_reader_entity
    helper_method :access_home_path, :entity_reader?
  end

  class_methods do
    def access_section(section, only: nil)
      keys = only ? Array(only).map(&:to_s) : ["*"]
      value = section.is_a?(Array) ? section.map(&:to_sym) : section.to_sym
      self.access_sections = access_sections.merge(keys.index_with { value })
    end

    # Les actions ouvertes, en lecture, à qui ne lit que la comptabilité d'une
    # structure (rôle « Compta SSI », Michael 2026-12-30). Tout écran non déclaré
    # lui reste fermé. Avant d'en déclarer un : ses données doivent toutes passer
    # par un modèle que borne `Accounting::EntityScope`, et ses liens par
    # `entity_open_path`. Preuve exigée dans spec/requests/entity_reader_spec.rb.
    def open_to_entity_readers(*actions)
      self.entity_reader_actions = actions.map(&:to_s).freeze
    end
  end

  private

  def current_access_section
    access_sections[action_name] || access_sections["*"] || :full
  end

  # Mêmes questions côté vues : `AccessHelper`.
  def section_readable?(section) = current_user&.can_read?(section) || false

  def section_writable?(section) = current_user&.can_write?(section) || false

  def authorize_access!
    return if current_user.nil? || current_user.restricted_to_experiences?

    # Un écran partagé entre deux sections (`access_section [a, b]`) s'ouvre au
    # meilleur des deux niveaux.
    levels = Array(current_access_section).map { |section| current_user.access_level(section) }
    level = levels.include?(:write) ? :write : levels.compact.first
    return if level == :write
    return if level == :read && (request.get? || request.head?)
    return @entity_reader = true if entity_reading_allowed?

    deny_access!(level == :read ? READ_ONLY : NO_ACCESS)
  end

  # Cette page n'est ouverte QUE par la lecture d'une structure : un compte qui
  # tient aussi toute la Comptabilité (Administratif) n'est pas borné.
  def entity_reader? = @entity_reader == true

  def entity_reading_allowed?
    (request.get? || request.head?) && entity_reader_actions.include?(action_name) && section_readable?(:entity_accounting)
  end

  # Les actions, leurs `before_action` et le rendu ne voient que sa structure.
  def within_reader_entity(&)
    return yield unless entity_reader?

    Accounting::EntityScope.new(forms: Access.entity_forms(current_user.access_roles)).within(&)
  end

  # La première page que le compte a le droit d'ouvrir : là où on le renvoie
  # quand il frappe à une porte fermée. `nil` pour un compte sans aucun rôle.
  def access_home_path
    return root_path if section_readable?(:calendar)
    return experiences_path if section_readable?(:events)
    return finance_accounts_path if section_readable?(:accounts)
    return finance_accounting_path if section_readable?(:accounting)
    return finance_situation_path if section_readable?(:situation)
    return map_path if section_readable?(:map)
    return guide_root_path if section_readable?(:guide)
    return dashboard_path if section_readable?(:everyone)
    return finance_journals_path if section_readable?(:entity_accounting)

    nil
  end

  def deny_access!(message)
    home = access_home_path

    if home.nil?
      render "access/none", layout: "devise", status: :forbidden, formats: :html
    elsif !request.format.html? && !request.format.turbo_stream?
      head :forbidden
    elsif turbo_frame_request?
      render plain: message, status: :forbidden
    elsif request.get? || request.head?
      redirect_to home, alert: message
    else
      redirect_back fallback_location: home, alert: message, status: :see_other
    end
  end
end
