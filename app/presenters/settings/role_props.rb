module Settings
  # Les rôles du jour (veilleur, nourrissage…), à ne pas confondre avec les rôles
  # d'accès (`AccessRoleProps`).
  class RoleProps < BaseProps
    def index
      people = Human.all.index_by { |human| human.id.to_s }
      {
        roles: Role.order(:name).map do |role|
          { id: role.id, name: role.name, url: view.edit_role_path(role),
            people: people.values_at(*role.role_team).compact.map { |human| pick(human) } }
        end,
        new_url: view.new_role_path
      }
    end

    def form(role)
      {
        role: { name: field(role.name), role_team: role.role_team.map(&:to_i) },
        people: Human.roles_enabled.order(:name).map { |human| pick(human) },
        **form_shell(role, index: view.roles_path)
      }
    end
  end
end
