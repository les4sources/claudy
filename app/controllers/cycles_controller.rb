# Les cycles : liste, bilan, clôture. Écrans React, données de `Cycles::PageProps`.
class CyclesController < InertiaController
  before_action :get_cycle, only: %i[show edit update destroy closing close]

  def index
    render inertia: page_props.index(Cycle.chronological)
  end

  def show
    render inertia: page_props.show(@cycle)
  end

  # Rituel de clôture : triage de ce qui reste, puis verrouillage.
  def closing
    return redirect_to(cycle_path(@cycle), notice: "Ce cycle est déjà clos.") if @cycle.closed?

    render inertia: page_props.closing(@cycle)
  end

  def close
    service = Cycles::CloseService.new(cycle: @cycle)
    if service.run
      redirect_to cycle_path(@cycle), notice: "Cycle clos : #{outcomes(service.summary)}."
    else
      redirect_to closing_cycle_path(@cycle), alert: service.error_message
    end
  end

  def new
    render inertia: page_props.form(Cycle.new)
  end

  def create
    service = Cycles::CreateService.new
    return refuse(service, new_cycle_path) unless service.run(params)

    redirect_to cycles_path, notice: "Le cycle a été créé."
  end

  def edit
    render inertia: page_props.form(@cycle)
  end

  def update
    service = Cycles::UpdateService.new(cycle: @cycle)
    return refuse(service, edit_cycle_path(@cycle)) unless service.run(params)

    redirect_to cycles_path, notice: "Le cycle a été mis à jour."
  end

  def destroy
    if @cycle.cycle_actions.exists?
      redirect_to cycles_path, alert: "Ce cycle contient des actions : il ne peut pas être supprimé."
    else
      @cycle.soft_delete!(validate: false)
      redirect_to cycles_path, notice: "Le cycle « #{@cycle.name} » a été supprimé."
    end
  end

  private

  # La barre des Cycles, au-dessus de l'écran.
  def set_presenters
    @organisation_view = true
  end

  def get_cycle
    @cycle = Cycle.find(params[:id])
  end

  def page_props = Cycles::PageProps.new(view: helpers)

  def outcomes(summary)
    done, deferred, dropped = summary.values_at(:done, :deferred, :dropped)
    "#{done} faite#{'s' if done > 1}, #{deferred} passée#{'s' if deferred > 1} au suivant, #{dropped} abandonnée#{'s' if dropped > 1}"
  end

  def refuse(service, path)
    errors = service.cycle.errors.to_hash.transform_values(&:first)
    return redirect_to(path, alert: service.error_message) if errors.empty?

    redirect_to path, inertia: { errors: errors }
  end
end
