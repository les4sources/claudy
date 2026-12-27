# Les membres d'un pôle (epic #239, phase 1), depuis l'écran de réglage du
# pôle : ajouter, changer de rôle, retirer.
#
# On ne détruit pas une adhésion, on la soft-delete : l'historique de qui a
# porté quel pôle a de la valeur, et PaperTrail le garde.
class TeamMembershipsController < InertiaController
  include SettingsReactScreen

  before_action :set_team
  before_action :set_membership, only: %i[update destroy]

  def create
    membership = former_membership || @team.team_memberships.build
    membership.assign_attributes(membership_params)
    return refuse(membership, edit_team_path(@team)) unless membership.valid?

    membership.deleted_at = nil
    membership.save!
    redirect_to edit_team_path(@team), notice: "#{membership.human.name} fait partie du pôle."
  end

  def update
    if @membership.update(membership_params.slice(:role))
      redirect_to edit_team_path(@team), notice: "#{@membership.human.name} : #{@membership.role_label.downcase} du pôle."
    else
      refuse(@membership, edit_team_path(@team))
    end
  end

  def destroy
    @membership.soft_delete!(validate: false)
    redirect_to edit_team_path(@team), status: :see_other, notice: "#{@membership.human&.name || 'Cette personne'} ne fait plus partie du pôle."
  end

  private

  def set_team = @team = Team.find(params[:team_id])
  def set_membership = @membership = @team.team_memberships.find(params[:id])

  # Quelqu'un qui revient reprend son adhésion d'avant : la base n'en admet
  # qu'une par personne et par pôle.
  def former_membership
    TeamMembership.with_deleted { @team.team_memberships.where.not(deleted_at: nil).find_by(human_id: membership_params[:human_id]) }
  end

  def membership_params
    params.require(:team_membership).permit(:human_id, :role)
  end
end
