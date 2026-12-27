# Paramètres › Rôles : les rôles du jour et qui peut les prendre.
class RolesController < InertiaController
  include SettingsReactScreen

  before_action :set_role, only: %i[show edit update destroy]

  def index
    render inertia: page_props.index
  end

  # La fiche ne disait rien de plus que le formulaire : l'adresse y mène.
  def show
    redirect_to edit_role_path(@role)
  end

  def new
    render inertia: page_props.form(Role.new)
  end

  def create
    operation = Roles::CreateService.new
    if operation.run(params)
      redirect_to roles_path, notice: "Le rôle « #{operation.role.name} » a été ajouté."
    else
      refuse(operation.role, new_role_path, operation.error_message)
    end
  end

  def edit
    render inertia: page_props.form(@role)
  end

  def update
    operation = Roles::UpdateService.new(role: @role)
    if operation.run(params)
      redirect_to roles_path, notice: "Le rôle « #{@role.name} » a été mis à jour."
    else
      refuse(@role, edit_role_path(@role), operation.error_message)
    end
  end

  def destroy
    @role.soft_delete!(validate: false)
    redirect_to roles_path, status: :see_other, notice: "Le rôle « #{@role.name} » a été supprimé."
  end

  private

  def set_role
    @role = Role.find(params[:id])
  end

  def page_props = Settings::RoleProps.new(view: helpers)
end
