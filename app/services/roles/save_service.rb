module Roles
  class SaveService < SaveRecordService
    saves :role, :name, role_team: []

    private

    # La liste à cocher envoie toujours un premier identifiant vide.
    def before_save(_submitted) = role.role_team.delete("")
  end
end
