module Chat
  # Qui est dans la messagerie : tout compte qui ouvre Claudy, porteurs
  # d'activité restreints compris (Michael, 2026-12-30 : « tous les utilisateurs
  # doivent pouvoir contacter chaque autre utilisateur »). Un compte désactivé
  # garde son nom sur ce qu'il a écrit, mais on ne lui écrit plus.
  class Directory
    # Un canal est ouvert à un groupe : « Sourciers », pas « Sourcier ».
    GROUPS = { "sourcier" => "Sourciers", "kid" => "Kids", "anier" => "Âniers", "porteur" => "Porteurs" }.freeze

    def self.member?(user) = user.present? && !user.member_deactivated? && (user.restricted_to_experiences? || user.can_read?(:everyone))

    def self.names = new.names

    # Tous les comptes, dans l'ordre des noms.
    def users = @users ||= accounts.sort_by { |user| AccentFolding.fold(name(user)) }

    def members = @members ||= users.select { |user| active?(user) }

    def member_ids = members.map(&:id)

    def names = users.to_h { |user| [user.id, name(user)] }

    # Le membre d'équipe ; un compte sans membre porte le début de son adresse.
    def name(user) = human(user)&.name.presence || user.email.to_s.split("@").first

    # Ceux qui peuvent lire une conversation. `membership_ids` évite une requête
    # par conversation quand on les a déjà.
    def audience(conversation, membership_ids: nil)
      return members.select { |user| (user.guide_roles & conversation.access_roles).any? || user.id == conversation.creator_id } if conversation.channel?

      ids = membership_ids || conversation.memberships.pluck(:user_id)
      members.select { |user| ids.include?(user.id) }
    end

    def to_props
      users.map do |user|
        avatar = AvatarProps.for(human(user), name: name(user))
        { id: user.id, name: avatar[:name], initials: avatar[:initials], tone: avatar[:tone], photo: avatar[:photo_url],
          roles: user.guide_roles, active: active?(user) }
      end
    end

    private

    def accounts = @accounts ||= User.all.to_a

    # Sans le `default_scope` de Human, qui cache les membres inactifs.
    def humans = @humans ||= Human.unscoped.where(id: accounts.filter_map(&:human_id)).index_by(&:id)

    def human(user) = humans[user.human_id]

    def active?(user)
      member = human(user)
      (member.nil? || member.status == "active") && (user.restricted_to_experiences? || user.can_read?(:everyone))
    end
  end
end
