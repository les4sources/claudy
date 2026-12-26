# Les gestes sur les actions d'un cycle. Chacun enregistre puis revient à l'écran
# d'où il part : la page du membre, ses archives ou la clôture.
class CycleActionsController < InertiaController
  COLLECTION = %i[create reorder archive_completed].freeze

  before_action :get_cycle_action, except: COLLECTION
  before_action :ensure_open_cycle, except: COLLECTION

  def create
    service = CycleActions::CreateService.new
    ok = service.run(params)
    @cycle_action = service.cycle_action
    answer(ok ? {} : refusal(service))
  end

  def update
    service = CycleActions::UpdateService.new(cycle_action: @cycle_action)
    answer(service.run(params) ? {} : refusal(service))
  end

  # Activité économique (epic #330, phase 1) : elle sort du budget d'heures.
  def toggle_economic
    @cycle_action.update!(economic: !@cycle_action.economic)
    answer
  end

  def toggle_completed
    @cycle_action.update!(completed: !@cycle_action.completed)
    answer
  end

  # Coche (ou décoche) UNE occurrence d'une action répétée (issue #338).
  def complete_occurrence
    step = params[:direction].to_s == "down" ? -1 : 1
    target = (@cycle_action.completed_occurrences.to_i + step).clamp(0, @cycle_action.occurrences.to_i)
    @cycle_action.update!(completed_occurrences: target)
    answer
  end

  # HEURES RÉELLES (epic #330, phase 2) : une heure de plus, une heure de moins.
  # Rien d'autre ne bouge `actual_hours`, absent des formulaires (décision 2).
  def add_actual_hour
    @cycle_action.add_actual_hour!
    answer
  end

  def remove_actual_hour
    @cycle_action.remove_actual_hour!
    answer
  end

  # Met l'action dans le sas « reportée » du cycle courant (elle sort du
  # comptage des heures). Le passage effectif au cycle suivant se fait avec
  # `defer_next` ou à la clôture.
  def defer
    @cycle_action.update!(category: :reportee)
    answer
  end

  # Passe l'action au cycle suivant : copie liée là-bas, issue « reportée » ici.
  def defer_next
    service = CycleActions::DeferService.new(cycle_action: @cycle_action)
    answer(service.run ? { notice: "« #{@cycle_action.label} » est passée au cycle « #{service.target_cycle.name} »." } : { alert: service.error_message })
  end

  # Annule un passage au cycle suivant : supprime la copie, rouvre l'origine.
  def undo_defer_next
    CycleAction.transaction do
      @cycle_action.deferred_to&.soft_delete!(validate: false)
      @cycle_action.update!(outcome: nil)
    end
    answer(notice: "Action ramenée dans ce cycle.")
  end

  # Copie l'action au cycle suivant, ou retire la copie si elle existe déjà
  # (epic #330, phase 4). L'origine ne bouge pas.
  def copy_next
    service = CycleActions::CopyService.new(cycle_action: @cycle_action)
    return answer(alert: service.error_message) unless service.run

    name = service.target_cycle.name
    answer(notice: service.copied? ? "Action copiée dans « #{name} »." : "Copie retirée de « #{name} ».")
  end

  # Triage depuis la page de clôture : fait, suivant ou archivé.
  def settle
    refusal = nil
    case params[:as]
    when "done" then @cycle_action.update!(completed: true)
    when "drop" then @cycle_action.archive!
    when "next"
      service = CycleActions::DeferService.new(cycle_action: @cycle_action)
      refusal = service.error_message unless service.run
    end
    redirect_to closing_cycle_path(@cycle), alert: refusal
  end

  def archive
    @cycle_action.archive!
    answer
  end

  def unarchive
    @cycle_action.unarchive!
    answer(notice: "« #{@cycle_action.label} » est revenue dans son cycle.")
  end

  def archive_completed
    human = Human.find(params[:human_id])
    cycle = Cycle.find(params[:cycle_id])
    scope = human.cycle_actions.for_cycle(cycle).live.where(completed: true)
    scope = scope.where(category: params[:category]) if params[:category].present?
    scope.update_all(archived_at: Time.current, outcome: CycleAction.outcomes[:done])
    redirect_to organisation_member_path(human.id, cycle_id: cycle.id), notice: "Actions cochées archivées."
  end

  # L'ordre d'une catégorie après un glisser-déposer, d'une catégorie à l'autre
  # compris.
  def reorder
    human = Human.find(params[:human_id])
    ids = Array(params[:ids]).map(&:to_i)
    actions = human.cycle_actions.where(id: ids).index_by(&:id)
    category = CycleAction.categories.fetch(params[:category])
    CycleAction.transaction do
      ids.each_with_index { |id, index| actions[id]&.update_columns(position: index, category: category) }
    end
    redirect_back_or_to organisation_member_path(human.id), allow_other_host: false
  end

  def destroy
    @cycle_action.soft_delete!(validate: false)
    answer
  end

  private

  def get_cycle_action
    @cycle_action = CycleAction.find(params[:id])
    @cycle = @cycle_action.cycle
  end

  def ensure_open_cycle
    answer(alert: "Ce cycle est clos : ses actions ne se modifient plus.") if @cycle.closed?
  end

  def answer(options = {})
    path = organisation_member_path(@cycle_action.human_id, cycle_id: @cycle_action.cycle_id)
    redirect_back_or_to path, allow_other_host: false, **options
  end

  def refusal(service)
    errors = service.cycle_action.errors.to_hash.transform_values(&:first)
    errors.any? ? { inertia: { errors: errors } } : { alert: service.error_message }
  end
end
