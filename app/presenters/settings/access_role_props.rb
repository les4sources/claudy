module Settings
  # Paramètres › Accès : ce que chaque compte peut ouvrir dans Claudy, et les
  # sections du Guide que lit chaque rôle.
  class AccessRoleProps < BaseProps
    def to_h
      {
        roles: Access::ROLES.map { |value, role| { value: value, label: role[:label], description: role[:description] } },
        users: User.includes(:human).order(:email).map { |user| account(user) },
        reader_roles: GuideChapter::READER_ROLES.map { |role| { value: role, label: Access.label(role) } },
        chapters: GuideChapter.ordered.map { |chapter| { id: chapter.id, name: chapter.draft? ? "#{chapter.title} (brouillon)" : chapter.title, roles: chapter.access_roles } },
        urls: { users: view.access_roles_path, chapters: view.access_guide_chapters_path }
      }
    end

    private

    def account(user)
      {
        id: user.id,
        name: user.linked_human&.name || user.email,
        email: (user.email if user.linked_human),
        note: note(user),
        roles: user.access_roles
      }
    end

    def note(user)
      return "Membre désactivé" if user.member_deactivated?

      "Restreint à ses activités" if user.restricted_to_experiences?
    end
  end
end
