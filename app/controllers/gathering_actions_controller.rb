# Les actions décidées en rassemblement. Leur écran est la page du rassemblement
# (React) ; le tableau de bord d'un membre, encore en Slim, les coche aussi.
class GatheringActionsController < BaseController
  before_action :set_gathering
  before_action :set_gathering_action, only: %i[update destroy toggle_completed]

  def create
    service = GatheringActions::CreateService.new(gathering: @gathering)
    if service.run(params)
      redirect_to gathering_path(@gathering), notice: "Action ajoutée."
    else
      redirect_to gathering_path(@gathering), alert: service.error_message
    end
  end

  def update
    service = GatheringActions::UpdateService.new(gathering_action: @gathering_action)
    if service.run(params)
      redirect_to gathering_path(@gathering), notice: "Action mise à jour."
    else
      redirect_to gathering_path(@gathering), alert: service.error_message
    end
  end

  def destroy
    @gathering_action.soft_delete!(validate: false)
    redirect_to gathering_path(@gathering), notice: "Action supprimée."
  end

  def toggle_completed
    @gathering_action.toggle_completed!
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back fallback_location: gathering_path(@gathering) }
    end
  end

  private

  def set_gathering
    @gathering = Gathering.find(params[:gathering_id])
  end

  def set_gathering_action
    @gathering_action = @gathering.gathering_actions.find(params[:id])
  end
end
