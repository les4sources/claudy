# Les rassemblements, en React (Michael 2026-12-17, puis 2026-12-26) : la liste et
# le formulaire (`Gatherings::ListProps`), la fiche (`Gatherings::PageProps`) dont
# les gestes (points, notes, actions, décisions, commentaires) passent par leurs
# contrôleurs, qui répondent par une redirection vers la page.
class GatheringsController < InertiaController
  before_action :get_gathering, only: %i[show edit update destroy update_report update_notes]

  # `?vue=passes` : ceux d'avant ; `?team_id=` : ceux d'un pôle.
  def index
    render inertia: list_props.index(team: Team.find_by(id: params[:team_id]), past: params[:vue] == "passes", page: params[:page])
  end

  def show
    render inertia: Gatherings::PageProps.new(gathering: @gathering, view: view_context, current_user: current_user).to_h
  end

  def new
    render inertia: list_props.form(Gathering.new)
  end

  def create
    service = Gatherings::CreateService.new
    if service.run(params)
      redirect_to gathering_path(service.gathering), notice: "Le rassemblement a été ajouté."
    else
      refuse(service, new_gathering_path)
    end
  end

  def edit
    render inertia: list_props.form(@gathering)
  end

  def update
    service = Gatherings::UpdateService.new(gathering: @gathering)
    if service.run(params)
      redirect_to gathering_path(@gathering), notice: "Le rassemblement a été mis à jour."
    else
      refuse(service, edit_gathering_path(@gathering))
    end
  end

  def update_report
    if @gathering.update(report_params)
      redirect_to gathering_path(@gathering), notice: "Le compte-rendu a été enregistré."
    else
      redirect_to gathering_path(@gathering), alert: "Le compte-rendu n'a pas pu être enregistré."
    end
  end

  # Les notes collaboratives, écrites sur la page même du rassemblement.
  def update_notes
    if @gathering.update(notes_params)
      redirect_to gathering_path(@gathering), notice: "Les notes ont été enregistrées."
    else
      redirect_to gathering_path(@gathering), alert: "Les notes n'ont pas pu être enregistrées."
    end
  end

  def destroy
    if @gathering.soft_delete!(validate: false)
      redirect_to gatherings_path, notice: "Le rassemblement a été supprimé."
    else
      redirect_to gathering_path(@gathering), alert: "Une erreur est survenue."
    end
  end

  # Depuis un jour de l'agenda : la catégorie donne les horaires. Le planning se
  # relit en entier, sur le trimestre d'où l'on vient (`from`).
  def quick_create
    category = GatheringCategory.find(params[:category_id])
    date = Date.parse(params[:date])
    gathering = build_from_category(category, date)
    gathering.save!

    if category.variable_time?
      redirect_to edit_gathering_path(gathering), notice: "Précise les horaires de ce rassemblement."
    else
      redirect_to sourciers_agenda_path(date: params[:from].presence || date.iso8601, anchor: "jour-#{date.iso8601}"),
                  notice: "« #{category.name} » ajouté le #{I18n.l(date, format: '%-d %B')}."
    end
  end

  private

  def get_gathering
    @gathering = Gathering.find(params[:id])
  end

  def list_props = Gatherings::ListProps.new(view: helpers)

  # Chaque refus sous son champ : début et fin se tapent en deux champs.
  FORM_FIELDS = { starts_at: :starts_at_date, ends_at: :ends_at_date, gathering_category: :gathering_category_id }.freeze

  def refuse(service, path)
    errors = service.gathering.errors.to_hash.transform_values(&:first).transform_keys { |key| FORM_FIELDS.fetch(key, key) }
    return redirect_to(path, alert: service.error_message) if errors.empty?

    redirect_to path, inertia: { errors: errors }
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
end
