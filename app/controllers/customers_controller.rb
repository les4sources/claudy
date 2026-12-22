class CustomersController < BaseController
  before_action :set_home_view
  before_action :get_customer, only: [:show, :edit, :update, :destroy, :merge, :merge_preview, :merge_commit, :reassign]

  breadcrumb "Clients", :customers_path, match: :exact

  PER_PAGE = 100

  def index
    @type = params[:type].presence_in(Customer::CUSTOMER_TYPES)
    @sort = params[:sort]
    @direction = params[:direction] == "asc" ? "asc" : "desc"

    # Compteur total (scalaire) calculé sur la relation NON groupée : la relation
    # `with_stay_counts` porte un GROUP BY dont le `.count` renverrait un hash et
    # casserait will_paginate. On l'injecte donc via `total_entries:`.
    filtered = Customer.search(params[:q])
    filtered = filtered.where(customer_type: @type) if @type
    total = filtered.count

    scope = filtered.with_stay_counts
    scope = if @sort == "stays"
      scope.order(Arel.sql("stays_count #{@direction.upcase}, customers.created_at DESC"))
    else
      scope.order(created_at: :desc)
    end

    paginated = scope.paginate(page: params[:page], per_page: PER_PAGE, total_entries: total)
    @customers = CustomerDecorator.decorate_collection(paginated)
  end

  # Autocomplete JSON pour la re-ventilation (recherche dynamique de client cible).
  def search
    customers = Customer.search(params[:q]).order(:first_name, :last_name, :email).limit(10)
    # `name` est GARANTI non vide (issue #232) : le JS de l'autocomplete s'en sert
    # comme libellé de repli, et un client sans email n'a plus d'adresse à
    # afficher à la place.
    render json: customers.map { |c| { id: c.id, name: c.display_name, email: c.email, phone: c.phone } }
  end

  def show
    breadcrumb @customer.display_name, customer_path(@customer)
    # Cibles possibles pour la re-ventilation des séjours (tout client sauf celui-ci).
    @reassign_targets = Customer.where.not(id: @customer.id).order(:first_name, :last_name, :email)
    @customer = CustomerDecorator.decorate(@customer)
    # Séjours préchargés pour l'affichage du total + des icônes de composition
    # (StaysCompositionHelper), sans N+1 sur la liste.
    @upcoming_stays = preload_stays_composition(@customer.upcoming_stays)
    @past_stays     = preload_stays_composition(@customer.past_stays)
    # Journal des emails envoyés — colonnes lourdes (corps HTML) exclues de la
    # liste : la modale les recharge à l'ouverture.
    @sent_emails = SentEmailDecorator.decorate_collection(
      @customer.sent_emails.recent.select(:id, :customer_id, :subject, :sent_at, :delivery_issue)
    )
  end

  def edit
    breadcrumb @customer.display_name, customer_path(@customer)
    breadcrumb "Modifier", edit_customer_path(@customer)
  end

  def update
    if @customer.update(customer_params)
      redirect_to customer_path(@customer), notice: "Le client a été mis à jour."
    else
      set_error_flash(@customer, @customer.errors.full_messages.join(", "))
      render :edit, status: :unprocessable_entity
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
                  alert: "Suppression impossible : #{@customer.deletion_blocker}. Re-ventilez ou supprimez d'abord ses séjours."
    end
  end

  # Step 1 of the merge flow: pick the target customer to merge the source into.
  def merge
    breadcrumb @customer.display_name, customer_path(@customer)
    breadcrumb "Fusionner", merge_customer_path(@customer)
    @candidates = Customer.where.not(id: @customer.id).search(params[:q]).order(created_at: :desc).limit(30)
  end

  # Step 2: confirmation screen listing what will be transferred before commit.
  def merge_preview
    @target = Customer.find(params[:target_id])
    if @target.id == @customer.id
      redirect_to merge_customer_path(@customer), alert: "Le client cible doit être différent de la source."
      return
    end
    @source = @customer
  end

  # Step 3: execute the merge via the service.
  def merge_commit
    target = Customer.find(params[:target_id])
    service = Customers::MergeService.new(source: @customer, target: target)
    if service.run
      redirect_to customer_path(target),
                  notice: "#{service.stays_moved} séjour(s) transféré(s). Le client source a été fusionné."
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
      redirect_to customer_path(@customer),
                  notice: "#{service.stays_moved} séjour(s) assigné(s) à #{target.display_name}."
    else
      redirect_to customer_path(@customer), alert: service.error_message
    end
  end

  private

  # Précharge tout ce dont la liste des séjours a besoin pour afficher le total et
  # les icônes de composition SANS N+1 : items→bookable (polymorphe) + activités,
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
        [nil, customer.errors.full_messages.join(", ")]
      end
    else
      [nil, "Choisissez un client existant ou renseignez un nouveau client."]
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

  # BaseController#render calls set_presenters on every render; this controller
  # has no dedicated presenter, so it is a no-op (same pattern as other
  # presenter-less controllers, e.g. BookingPricesController).
  def set_presenters; end
end
