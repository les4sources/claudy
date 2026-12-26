# Les clients : liste, fiche, formulaire, fusion de deux clients. Écrans React ;
# les données viennent de `Customers::PageProps`.
class CustomersController < InertiaController
  before_action :set_home_view
  before_action :get_customer, only: [:show, :edit, :update, :destroy, :merge, :merge_preview, :merge_commit, :reassign]

  PER_PAGE = 100

  def index
    type = params[:type].presence_in(Customer::CUSTOMER_TYPES)
    by_stays = params[:sort] == "stays"
    direction = params[:direction] == "asc" ? "asc" : "desc"

    # Compteur total (scalaire) calculé sur la relation NON groupée : la relation
    # `with_stay_counts` porte un GROUP BY dont le `.count` renverrait un hash et
    # casserait will_paginate. On l'injecte donc via `total_entries:`.
    filtered = Customer.search(params[:q])
    filtered = filtered.where(customer_type: type) if type
    total = filtered.count

    scope = filtered.with_stay_counts
    scope = by_stays ? scope.order(Arel.sql("stays_count #{direction}, customers.created_at DESC")) : scope.order(created_at: :desc)
    customers = scope.paginate(page: params[:page], per_page: PER_PAGE, total_entries: total)

    render inertia: page_props.index(customers, total: total, per_page: PER_PAGE,
                                     filters: { q: params[:q].to_s, type: type, sort: ("stays" if by_stays), direction: direction })
  end

  # Autocomplete JSON pour la re-ventilation (recherche dynamique de client cible).
  def search
    customers = Customer.search(params[:q]).order(:first_name, :last_name, :email).limit(10)
    # `name` est GARANTI non vide (issue #232) : le JS de l'autocomplete s'en sert
    # comme libellé de repli, et un client sans email n'a plus d'adresse à
    # afficher à la place.
    render json: customers.map { |c| { id: c.id, name: c.display_name, email: c.email, phone: c.phone } }
  end

  # `?email=12` ouvre un email envoyé ; `targets` (tous les autres clients) ne se
  # charge qu'à l'ouverture de la fenêtre « Assigner à un autre client ».
  def show
    email = @customer.sent_emails.find(params[:email]) if params[:email].present?
    customer = @customer
    props = page_props
    render inertia: props.show(@customer, upcoming: preload_stays_composition(@customer.stays.current_and_future),
                                          past: preload_stays_composition(@customer.stays.past))
                         .merge(email: email && props.email(email), targets: InertiaRails.optional { props.targets(customer) })
  end

  def edit
    render inertia: page_props.form(@customer)
  end

  def update
    if @customer.update(customer_params)
      redirect_to customer_path(@customer), notice: "Le client a été mis à jour."
    else
      redirect_to edit_customer_path(@customer), inertia: { errors: @customer.errors.to_hash.transform_values(&:first) }
    end
  end

  # Suppression d'un client — strictement gardée pour l'assainissement de
  # l'historique. On ne supprime QUE les clients orphelins (aucun séjour vivant) :
  # cf. Customer#deletable?. La suppression est un soft-delete (soft_deletion +
  # PaperTrail), jamais un hard destroy (principe : rien ne se perd). Un client
  # avec un séjour vivant est refusé, sa fiche listant la raison.
  def destroy
    if @customer.deletable?
      name = @customer.display_name
      @customer.soft_delete!
      redirect_to customers_path, notice: "Le client #{name} a été supprimé."
    else
      redirect_to customer_path(@customer),
                  alert: "Suppression impossible : #{@customer.deletion_blocker}. Assigne ou supprime d'abord ses séjours."
    end
  end

  # Step 1 of the merge flow: pick the target customer to merge the source into.
  def merge
    candidates = Customer.where.not(id: @customer.id).search(params[:q]).order(created_at: :desc).limit(30)
    render inertia: page_props.merge(@customer, candidates, query: params[:q])
  end

  # Step 2: confirmation screen listing what will be transferred before commit.
  def merge_preview
    target = Customer.find(params[:target_id])
    return redirect_to(merge_customer_path(@customer), alert: "Choisis un autre client que lui-même.") if target.id == @customer.id

    render inertia: page_props.merge_preview(@customer, target)
  end

  # Step 3: execute the merge via the service.
  def merge_commit
    target = Customer.find(params[:target_id])
    source_name = @customer.name
    service = Customers::MergeService.new(source: @customer, target: target)
    if service.run
      redirect_to customer_path(target),
                  notice: "#{stays_label(service.stays_moved)} #{service.stays_moved > 1 ? 'transférés' : 'transféré'}. Le client #{source_name} a été fusionné."
    else
      redirect_to merge_customer_path(@customer), alert: service.error_message
    end
  end

  # Re-ventilation : transfère les séjours cochés du client courant (souvent le
  # fourre-tout) vers une cible — soit un client existant (target_id), soit un
  # nouveau client créé à la volée (new_customer). S'appuie sur le même
  # MergeService que la fusion de doublons (AC-50/52/53/54).
  def reassign
    stay_ids = Array(params[:stay_ids]).reject(&:blank?)
    if stay_ids.empty?
      redirect_to customer_path(@customer), notice: "Aucun séjour sélectionné."
      return
    end

    target, error = resolve_reassign_target
    if target.nil?
      redirect_to customer_path(@customer), alert: error
      return
    end

    service = Customers::MergeService.new(source: @customer, target: target)
    if service.run(stay_ids: stay_ids)
      # Vidé de son dernier séjour, le client est archivé : sa fiche n'existe plus.
      back = @customer.deleted_at? ? target : @customer
      redirect_to customer_path(back), notice: "#{stays_label(service.stays_moved)} #{service.stays_moved > 1 ? 'assignés' : 'assigné'} à #{target.name}."
    else
      redirect_to customer_path(@customer), alert: service.error_message
    end
  end

  private

  # Précharge tout ce dont la liste des séjours a besoin pour afficher le total et
  # la composition SANS N+1 : items→bookable (polymorphe) + activités,
  # puis — pour les seuls SpaceBooking — leurs espaces (classés salle/cuisine dans
  # `StaysCompositionHelper`). Le préchargement des espaces est fait à part car il
  # ne concerne qu'un type de bookable polymorphe (Booking/Camping/Van n'ont pas
  # d'espaces). Retourne un Array de Stay prêt à décorer.
  def preload_stays_composition(relation)
    stays = relation.includes(:experience_bookings, stay_items: :bookable).to_a
    space_bookings = stays.flat_map(&:stay_items)
                          .select { |item| item.bookable_type == "SpaceBooking" }
                          .filter_map(&:bookable)
    if space_bookings.any?
      ActiveRecord::Associations::Preloader.new(
        records: space_bookings,
        associations: { space_reservations: :space }
      ).call
    end
    stays
  end

  # Returns [target_customer, nil] on success or [nil, error_message] on failure.
  def resolve_reassign_target
    if params[:target_id].present?
      [Customer.find(params[:target_id]), nil]
    elsif new_customer_identity_present?
      customer = Customer.new(new_customer_params)
      if customer.save
        [customer, nil]
      else
        [nil, customer.errors.map(&:message).uniq.join(", ")]
      end
    else
      [nil, "Choisis un client ou décris le nouveau."]
    end
  end

  # Un nouveau client cible se crée dès qu'il porte une IDENTITÉ (issue #232) :
  # un nom suffit, l'email n'est plus requis. Le modèle refuse de toute façon une
  # fiche sans nom ni email.
  def new_customer_identity_present?
    %i[email first_name last_name organization_name].any? do |field|
      params.dig(:new_customer, field).present?
    end
  end

  def new_customer_params
    params.require(:new_customer).permit(
      :first_name, :last_name, :email, :phone, :customer_type, :organization_name, :language
    )
  end

  def get_customer
    @customer = Customer.find(params[:id])
  end

  def customer_params
    params.require(:customer).permit(
      :first_name, :last_name, :email, :phone, :customer_type, :organization_name,
      :vat_number, :peppol_id, :address_line, :address_zip, :address_city,
      :address_country, :language, :marketing_consent, :nps_eligible, :internal, :notes
    )
  end

  def set_home_view
    @home_view = true
  end

  def page_props = Customers::PageProps.new(view: helpers)

  def stays_label(count) = "#{count} séjour#{'s' if count > 1}"
end
