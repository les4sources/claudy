# Les points de l'ordre du jour d'un rassemblement. Leur écran est la page du
# rassemblement (`gatherings/show`, React) : chaque geste y revient.
class AgendaItemsController < BaseController
  before_action :set_gathering
  before_action :set_agenda_item, only: %i[update destroy toggle_completed move]

  def create
    service = AgendaItems::CreateService.new(gathering: @gathering, author: current_human)
    if service.run(params)
      redirect_to gathering_path(@gathering), notice: "Point ajouté à l'ODJ."
    else
      redirect_to gathering_path(@gathering), alert: service.error_message
    end
  end

  def update
    service = AgendaItems::UpdateService.new(agenda_item: @agenda_item)
    if service.run(params)
      redirect_to gathering_path(@gathering), notice: "Point mis à jour."
    else
      redirect_to gathering_path(@gathering), alert: service.error_message
    end
  end

  def destroy
    @agenda_item.soft_delete!(validate: false)
    redirect_to gathering_path(@gathering), notice: "Point supprimé."
  end

  def toggle_completed
    @agenda_item.update!(completed: !@agenda_item.completed)
    redirect_to gathering_path(@gathering)
  end

  # Reporter un point : seulement vers un autre rassemblement du même type.
  def move
    target = Gathering.find(params[:target_gathering_id])
    if target.gathering_category_id != @gathering.gathering_category_id || target.id == @gathering.id
      head :unprocessable_entity and return
    end

    next_position = (target.agenda_items.maximum(:position) || -1) + 1
    @agenda_item.update!(gathering_id: target.id, position: next_position)
    redirect_to gathering_path(@gathering), notice: "Point déplacé vers le prochain rassemblement."
  end

  def reorder
    list_value = AgendaItem.lists[params[:list].to_s]
    ids = Array(params[:ids]).map(&:to_i)

    AgendaItem.transaction do
      ids.each_with_index do |id, index|
        attrs = { position: index }
        attrs[:list] = list_value if list_value
        @gathering.agenda_items.where(id: id).update_all(attrs)
      end
    end

    redirect_to gathering_path(@gathering)
  end

  private

  def set_gathering
    @gathering = Gathering.find(params[:gathering_id])
  end

  def set_agenda_item
    @agenda_item = @gathering.agenda_items.find(params[:id])
  end
end
