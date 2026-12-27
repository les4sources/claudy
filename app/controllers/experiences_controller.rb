# Les activités : liste, fiche (avec la grille de ses créneaux) et formulaire.
# Écrans React ; les données viennent de `Experiences::IndexProps`, `ShowProps`
# et `FormProps`.
class ExperiencesController < InertiaController
  access_section :events
  before_action :get_experience, only: [:show, :edit, :update, :destroy, :publish, :unpublish]

  # Un porteur restreint ne voit QUE ses propres activités (son planning).
  def index
    render inertia: Experiences::IndexProps.new(month: params[:month], human_id: restricted_human_id,
                                                can_edit: can_edit?, view: helpers).to_h
  end

  # `?month=YYYY-MM` navigue dans la grille des créneaux, passé compris.
  def show
    render inertia: Experiences::ShowProps.new(experience: @experience, month: params[:month],
                                               restricted: current_user&.restricted_to_experiences? || false,
                                               can_edit: can_edit?, view: helpers).to_h
  end

  def new
    render_form(Experience.new)
  end

  def create
    service = Experiences::CreateService.new
    if service.run(params)
      redirect_to experience_path(service.experience), notice: "« #{service.experience.name} » est ajoutée."
    else
      redirect_to new_experience_path, inertia: { errors: form_errors(service) }
    end
  end

  def edit
    render_form(@experience)
  end

  def update
    service = Experiences::UpdateService.new(experience: @experience)
    if service.run(params)
      redirect_to experience_path(service.experience), notice: "L'activité est mise à jour."
    else
      redirect_to edit_experience_path(@experience), inertia: { errors: form_errors(service) }
    end
  end

  # Publication sur le site les4sources.be (catalogue). Le slug (optionnel)
  # n'est pris en compte qu'à la première publication ; ensuite il est figé.
  def publish
    Experiences::PublishService.new(experience: @experience).publish!(slug: params[:slug])
    redirect_to experience_path(@experience),
                notice: "L'activité est publiée sur le site : #{@experience.public_path}"
  rescue ActiveRecord::RecordInvalid => e
    redirect_to experience_path(@experience),
                alert: "Publication impossible : #{e.record.errors.full_messages.join(', ')}"
  end

  def unpublish
    Experiences::PublishService.new(experience: @experience).unpublish!
    redirect_to experience_path(@experience),
                notice: "L'activité n'est plus publiée sur le site."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to experience_path(@experience),
                alert: "Dépublication impossible : #{e.record.errors.full_messages.join(', ')}"
  end

  def destroy
    if @experience.soft_delete!(validate: false)
      redirect_to experiences_path,
                  notice: "L'activité '#{@experience.name}' a été supprimée."
    else
      redirect_to experience_path(@experience), alert: "L'activité n'a pas pu être supprimée."
    end
  end

  private

  # `human_id` de cloisonnement quand le porteur est restreint à ses activités,
  # sinon `nil` (pas de restriction). Fail-closed : un porteur restreint sans
  # `human_id` ne verra aucune activité plutôt que toutes.
  def restricted_human_id
    current_user&.restricted_to_experiences? ? current_user.human_id : nil
  end

  def get_experience
    @experience = Experience.find(params[:id])
    # Un porteur restreint ne peut consulter qu'une de SES activités.
    if restricted_human_id && !@experience.carried_by?(restricted_human_id)
      redirect_to experiences_path
    end
  end

  # La section « Paramètres » de la coquille : sa barre d'onglets, son entrée
  # allumée et le titre de la barre du haut sur téléphone.
  def set_presenters
    @settings_view = true
  end

  # Un compte restreint à ses activités les gère sans rôle d'accès.
  def can_edit? = helpers.section_writable?(:events) || current_user.restricted_to_own_activities?

  def render_form(experience)
    render inertia: Experiences::FormProps.new(experience: experience, view: helpers).to_h
  end

  # Un message par champ, pour le poser sous le bon.
  def form_errors(service)
    errors = service.experience.errors
    return { base: service.error_message } if errors.empty?

    errors.messages.to_h { |field, messages| [field.to_s.delete_suffix("_cents"), messages.first.upcase_first] }
  end
end
