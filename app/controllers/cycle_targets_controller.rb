# Les targets d'un membre sur un cycle (epic #330, phase 3) : ajouter, cocher,
# supprimer, depuis sa page.
class CycleTargetsController < InertiaController
  before_action :get_target, only: %i[toggle_achieved destroy]

  def create
    @human = Human.find(params[:human_id])
    @cycle = Cycle.find(params[:cycle_id])
    # Un libellé vide n'est pas une erreur : c'est Entrée dans un champ vide.
    change { @cycle.cycle_targets.create!(human: @human, label: params[:label]) if params[:label].present? }
  end

  def toggle_achieved
    change { @target.toggle_achieved! }
  end

  def destroy
    change { @target.destroy }
  end

  private

  def get_target
    @target = CycleTarget.find(params[:id])
    @human = @target.human
    @cycle = @target.cycle
  end

  def change
    path = organisation_member_path(@human.id, cycle_id: @cycle.id)
    return redirect_to(path, alert: "Ce cycle est clos : ses targets ne se modifient plus.") if @cycle.closed?

    yield
    redirect_to path
  end
end
