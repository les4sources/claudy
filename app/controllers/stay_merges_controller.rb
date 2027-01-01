# Fusion de séjours depuis l'agenda et la fiche client (epic #81, phase 2).
# Trois réponses JSON (`Stays::MergeProps`) pour la fenêtre de fusion. Aucune
# vérité n'est recalculée à l'écran.
class StayMergesController < InertiaController
  include StaySheetResponse

  # Lequel garder : les séjours choisis, avec une suggestion motivée.
  def setup
    stays = load_stays
    return refuse if stays.size < 2

    render json: camelize_props(merge_props.setup(stays))
  end

  # Ce que donnera la fusion, sans rien écrire. Reçoit `target_id` + `stay_ids[]`.
  def preview
    stays = load_stays
    return refuse if stays.size < 2

    target = resolve_target(stays)
    return refuse(message: "Le séjour à garder ne fait pas partie de la sélection.") if target.nil?

    render json: camelize_props(merge_props.preview(target: target, sources: stays - [target]))
  end

  # La fusion (Stays::MergeService), puis l'adresse où aller ; le message attend
  # en flash. En cas d'échec, l'aperçu revient avec l'erreur (422).
  def create
    stays = load_stays
    return refuse if stays.size < 2

    target = resolve_target(stays)
    return refuse(message: "Le séjour à garder ne fait pas partie de la sélection.") if target.nil?
    sources = stays - [target]

    service = Stays::MergeService.new(target: target, sources: sources)
    if service.run
      target.reload
      flash[:notice] = success_message(target, sources)
      render json: { redirect: redirect_url(target) }
    else
      render json: camelize_props(merge_props.preview(target: target, sources: sources, error: service.error_message)),
             status: :unprocessable_entity
    end
  end

  private

  # Séjours candidats à la fusion, préchargés pour éviter les N+1 des aperçus.
  def load_stays
    ids = Array(params[:stay_ids]).map(&:to_i).uniq.reject(&:zero?)
    stays = Stay.where(id: ids)
                # `rich_text_internal_notes` : depuis l'issue #313 l'aperçu de fusion teste
                # la présence d'une note interne sur le texte riche — sans ce préchargement,
                # une requête par séjour candidat.
                .includes(:customer, :meal_orders, :rich_text_internal_notes,
                          experience_bookings: { experience_availability: :experience },
                          stay_items: :bookable)
                .order(:arrival_date, :id)
                .to_a
    preload_public_notes(stays)
    stays
  end

  # `public_notes` est de l'ActionText (`has_rich_text`) porté par Booking et
  # SpaceBooking UNIQUEMENT. Le `bookable` étant polymorphe (types mixtes —
  # Camping/Van n'ont pas de rich text), on ne peut pas l'`includes` dans la
  # requête ci-dessus sans lever une erreur ; on précharge donc le rich text sur
  # le seul sous-ensemble concerné, pour que la carte de désignation puisse tester
  # la présence d'une note publique sans N+1.
  def preload_public_notes(stays)
    notable = stays.flat_map(&:stay_items)
                   .map(&:bookable)
                   .select { |b| b.is_a?(Booking) || b.is_a?(SpaceBooking) }
    return if notable.empty?

    ActiveRecord::Associations::Preloader.new(
      records: notable, associations: :rich_text_public_notes
    ).call
  end

  # Résout le survivant STRICTEMENT parmi les séjours postés : un `target_id`
  # forgé hors sélection ne doit jamais retomber silencieusement sur un autre
  # séjour (le survivant serait choisi à l'insu de l'admin). Sans `target_id`
  # (ouverture de l'étape B sans passer par A), repli déterministe : plus petit id.
  def resolve_target(stays)
    return stays.min_by(&:id) if params[:target_id].blank?

    stays.find { |s| s.id == params[:target_id].to_i }
  end

  # Garde-fou serveur : moins de 2 séjours résolus = fusion impossible (422).
  def refuse(message: "Choisis au moins deux séjours à fusionner.")
    render json: { error: message }, status: :unprocessable_entity
  end

  def merge_props = Stays::MergeProps.new(view: helpers)

  # Destination après la fusion : la page d'où elle a été demandée (`return_url`,
  # la fiche client), sinon l'agenda au mois du séjour gardé. STRICTEMENT un
  # chemin interne (commence par « / » mais pas « // », ni schéma ni hôte).
  def redirect_url(target)
    default = root_path(date: target.arrival_date&.strftime("%Y-%m-%d"))
    raw = params[:return_url].to_s
    return default unless raw.start_with?("/") && !raw.start_with?("//")

    uri = URI.parse(raw)
    uri.scheme.present? || uri.host.present? ? default : uri.to_s
  rescue URI::InvalidURIError
    default
  end

  def success_message(target, sources)
    ids = sources.map { |s| "##{s.id}" }.join(" et ")
    total = helpers.humanized_money_with_symbol(target.total_amount)
    balance = helpers.humanized_money_with_symbol(Money.new(target.amount_due_cents))
    "Séjour#{'s' if sources.size > 1} #{ids} fusionné#{'s' if sources.size > 1} dans ##{target.id} — total recalculé : #{total}, solde : #{balance}."
  end
end
