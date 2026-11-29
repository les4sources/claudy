class GatheringsController < BaseController
  before_action :get_gathering, only: [:show, :notes, :edit, :update, :destroy, :update_report, :update_notes]

  breadcrumb "Organisation", :root_path, match: :exact
  breadcrumb "Rassemblements", :gatherings_path, match: :exact

  def index
    @teams = Team.ordered
    @team = Team.find_by(id: params[:team_id])

    scope = Gathering.all.includes(:gathering_category, :teams).order(starts_at: :desc)
    scope = scope.for_team(@team.id) if @team

    @gatherings = GatheringDecorator.decorate_collection(scope)
  end

  def show
    @gathering = GatheringDecorator.new(@gathering)
  end

  # Note complète, mise en forme, dans la modale Turbo du layout : la fiche
  # n'en montre qu'un extrait en texte brut.
  def notes
    @gathering = GatheringDecorator.new(@gathering)
    render layout: "modal"
  end

  def new
    @gathering = Gathering.new
  end

  def create
    service = Gatherings::CreateService.new
    if service.run(params)
      redirect_to gathering_path(service.gathering),
                  notice: "Le rassemblement a été ajouté."
    else
      @gathering = service.gathering
      set_error_flash(service.gathering, service.error_message)
      render :new
    end
  end

  def edit
    @gathering.starts_at_date = @gathering.starts_at.to_date
    @gathering.ends_at_date = @gathering.ends_at.to_date
    @gathering.starts_at_time = @gathering.starts_at.to_time
    @gathering.ends_at_time = @gathering.ends_at.to_time
  end

  def update
    service = Gatherings::UpdateService.new(
      gathering: Gathering.find(params[:id])
    )
    if service.run(params)
      redirect_to gathering_path(service.gathering),
                  notice: "Le rassemblement a été mis à jour."
    else
      @gathering = service.gathering
      set_error_flash(service.gathering, service.error_message)
      render :edit,
             status: :unprocessable_entity,
             alert: service.error_message
    end
  end

  def update_report
    if @gathering.update(report_params)
      redirect_to gathering_path(@gathering),
                  notice: "Le compte-rendu a été enregistré."
    else
      @gathering = GatheringDecorator.new(@gathering)
      set_error_flash(@gathering.object, "Le compte-rendu n'a pas pu être enregistré.")
      render :show, status: :unprocessable_entity
    end
  end

  # Les notes collaboratives, écrites sur la page même du rassemblement.
  def update_notes
    if @gathering.update(notes_params)
      redirect_to gathering_path(@gathering, anchor: "gathering_notes_section"),
                  notice: "Les notes ont été enregistrées."
    else
      @gathering = GatheringDecorator.new(@gathering)
      set_error_flash(@gathering.object, "Les notes n'ont pas pu être enregistrées.")
      render :show, status: :unprocessable_entity
    end
  end

  def destroy
    if @gathering.soft_delete!(validate: false)
      redirect_to gatherings_path,
                  notice: "Le rassemblement a été supprimé."
    else
      flash.now[:alert] = "Une erreur est survenue."
      render :show
    end
  end

  def quick_create
    category = GatheringCategory.find(params[:category_id])
    date = Date.parse(params[:date])
    gathering = build_from_category(category, date)
    gathering.save!

    if category.variable_time?
      redirect_to edit_gathering_path(gathering),
                  notice: "Précisez les horaires de ce rassemblement."
    else
      respond_to do |format|
        format.turbo_stream do
          @gathering = GatheringDecorator.new(gathering)
          @date = date
        end
        format.html { redirect_to root_path(view: "organisation", start_date: date.iso8601) }
      end
    end
  end

  private

  def get_gathering
    @gathering = Gathering.find(params[:id])
  end

  def report_params
    params.require(:gathering).permit(:report)
  end

  def notes_params
    params.require(:gathering).permit(:notes)
  end

  def build_from_category(category, date)
    start_offset_seconds =
      if category.default_start_time.present?
        category.default_start_time.seconds_since_midnight.to_i
      else
        12 * 3600
      end
    duration_minutes = category.default_duration_minutes || 60

    starts_at = date.in_time_zone.beginning_of_day + start_offset_seconds.seconds
    ends_at = starts_at + duration_minutes.minutes

    Gathering.new(
      gathering_category: category,
      starts_at: starts_at,
      ends_at: ends_at
    )
  end

  def set_presenters
    @menu_presenter = Components::MenuPresenter.new(
      active_primary: "organisation",
      active_secondary: "gatherings"
    )
  end
end
