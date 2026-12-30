# Canal ADMIN de validation des activités (epic #55, Phase 2) et CRUD admin
# d'une activité sur un séjour (epic #55, Phase 6).
#
# Scoping d'autorisation : un compte « accès restreint aux activités » ne voit
# et n'agit que sur les `ExperienceBooking` de ses propres `Experience` ;
# l'équipe et l'accueil voient tout (cf. `User#restricted_to_own_activities?`).
# Toute la règle est centralisée dans `ExperienceBooking.for_user` (édition /
# suppression / validation) et `Experience.for_user` (création) — on
# charge TOUJOURS via ces portées, si bien qu'un porteur restreint qui cible
# l'ID d'une réservation ou d'une activité d'un autre porteur obtient un 404 / un
# refus (jamais une action réussie hors périmètre).
class ExperienceBookingsController < InertiaController
  include StaySheetResponse

  access_section :events
  before_action :load_scoped_booking,
                only: [:show, :update, :destroy, :restore, :confirm, :new_refusal, :refuse, :record_outcome, :payout]

  def index
    render inertia: ExperienceBookings::BoardProps.new(
      board: ExperienceBookings::Board.new(scope: ExperienceBooking.for_user(current_user), view: params[:vue]),
      awaiting_outcome_count: awaiting_outcome_scope.count,
      # Un compte restreint à ses activités valide les siennes sans rôle d'accès.
      can_decide: helpers.section_writable?(:events) || current_user.restricted_to_own_activities?,
      view: helpers
    ).to_h
  end

  # La fiche admin d'UNE réservation (epic #242, phase 4). Elle n'existait pas :
  # une réservation ne vivait que dans la liste et dans la modale du séjour, donc
  # rien à quoi accrocher un fil de commentaires, et aucune adresse vers laquelle
  # pointer une notification. Le scoping `for_user` s'applique comme partout —
  # un porteur ne voit que ses créneaux.
  def show
    render inertia: ExperienceBookings::ShowProps.new(booking: @booking, current_user: current_user, view: helpers).to_h
  end

  # « À confirmer » (epic #244, phase 2) : ce qui a été confirmé, est passé, et
  # n'a pas encore dit s'il a eu lieu.
  #
  # Un porteur n'y voit que ses créneaux ; un admin global voit tout et peut
  # trancher en masse — après une saison, la file se solde en un geste, pas en
  # quarante clics.
  def outcomes
    bookings = awaiting_outcome_scope
               .includes(experience_availability: :experience, stay: :customer)
               .order("experience_availabilities.available_on ASC, experience_availabilities.starts_at ASC")
               .to_a
    render inertia: ExperienceBookings::OutcomesProps.new(bookings: bookings, bulk: current_user&.global_admin?,
                                                          view: helpers).to_h
  end

  # Un verdict sur UNE réservation.
  def record_outcome
    @booking.record_outcome!(params[:outcome], by: current_user&.human,
                                               performed_by: @booking.performer_among_carriers(params[:performed_by_id]))
    redirect_back fallback_location: outcomes_experience_bookings_path,
                  notice: "« #{@booking.experience.name} » — #{@booking.outcome_label.downcase}."
  rescue ExperienceBooking::OutcomeNotRecordable, ArgumentError => e
    redirect_back fallback_location: outcomes_experience_bookings_path, alert: e.message
  end

  # Le geste en masse de l'admin global. Un porteur qui tenterait l'URL n'a de
  # toute façon accès qu'à ses propres réservations (`for_user`) — la garde
  # ci-dessous ne fait qu'éviter de lui proposer un écran qu'il ne comprendrait
  # pas.
  def bulk_outcome
    ids = Array(params[:experience_booking_ids]).compact_blank
    bookings = ExperienceBooking.for_user(current_user).where(id: ids)

    posés = 0
    refusés = []
    bookings.each do |booking|
      booking.record_outcome!(params[:outcome], by: current_user&.human)
      posés += 1
    rescue ExperienceBooking::OutcomeNotRecordable, ArgumentError => e
      refusés << "#{booking.experience.name} : #{e.message}"
    end

    flash[:alert] = refusés.join(" · ") if refusés.any?
    redirect_to outcomes_experience_bookings_path,
                notice: "#{posés} activité(s) mise(s) à jour."
  end

  # Ajout d'une activité SUR un séjour (epic #55, Phase 6). L'accueil a déjà pris
  # contact avec le porteur (Michael, 2026-12-30) : il choisit l'activité, le
  # jour et l'heure convenus, sans qu'un créneau ait été ouvert
  # (`Activities::GroupSlot`), et le STATUT INITIAL :
  #   * `pending`   → à confirmer : comptée au total, pas encore exigible, et
  #     confirmée plus tard d'un clic. Aucun email ;
  #   * `confirmed` → directement confirmée, exigible aussitôt (Phase 3).
  # L'activité est cherchée via `Experience.for_user` : un porteur ne peut
  # ajouter que LES SIENNES.
  def create
    @stay = Stay.find(params[:stay_id])
    experience = Experience.for_user(current_user).find_by(id: create_params[:experience_id])

    # Hors périmètre du porteur OU inexistante : même réponse.
    return deny_out_of_scope unless experience

    booking = add_booking!(experience)
    refresh_stay_totals!(@stay)
    ActivitySelectionMailer.booking_added_by_team(booking).deliver_later if booking.tell_customer?
    respond_with_stay(@stay, notice: "Activité « #{experience.name} » ajoutée au séjour#{told(booking)}.")
  rescue ServiceError, ActiveRecord::RecordInvalid => e
    respond_with_stay(@stay, alert: refusal(e, "Ajout impossible."))
  end

  # Édition : participants, durée effective (Michael 2026-10-23), qui l'anime,
  # jour et heure (Michael 2026-12-30) — et toggle historique de statut
  # (Phase 1), conservé. Le modèle interdit de passer en `refused` sans raison.
  # Toute modification recalcule le total du séjour.
  def update
    @booking.capacity_override = true
    moved = false
    ExperienceBooking.transaction do
      @booking.update!(booking_update_params)
      moved = @booking.move_to!(**new_time) if new_time
    end
    refresh_stay_totals!(@booking.stay)
    respond_with_stay(@booking.stay, notice: update_notice(moved: moved), any: :ok)
  rescue ServiceError, ActiveRecord::RecordInvalid => e
    respond_with_stay(@booking.stay, alert: refusal(e, "Modification impossible."), any: :unprocessable_entity)
  end

  # Retrait d'une activité d'un séjour (Phase 6). `ExperienceBooking` n'a pas de
  # soft-deletion propre : on bascule en `cancelled` (exclu du scope `active` et
  # donc du total — cf. `Stay#recompute_aggregates!`). PaperTrail garde la trace.
  def destroy
    @booking.update!(status: "cancelled")
    refresh_stay_totals!(@booking.stay)
    notice = "Activité « #{@booking.experience.name} » retirée du séjour."
    respond_to do |format|
      format.html { redirect_to stay_path(@booking.stay), notice: notice }
      format.json { render_sheet(@booking.stay, notice: notice) }
      format.any  { head :ok }
    end
  end

  # « Rétablir » une activité retirée par erreur (Michael, 2026-10-19) : elle
  # reprend son statut d'avant le retrait et revient dans le total. Aucun email.
  def restore
    @booking.restore!
    refresh_stay_totals!(@booking.stay)
    notice = "Activité « #{@booking.experience.name} » rétablie."
    respond_to do |format|
      format.html { redirect_to stay_path(@booking.stay), notice: notice }
      format.json { render_sheet(@booking.stay, notice: notice) }
    end
  rescue ExperienceBooking::NotRestorable, ActiveRecord::RecordInvalid => e
    respond_to do |format|
      format.html { redirect_to stay_path(@booking.stay), alert: e.message }
      format.json { render_sheet(@booking.stay, alert: e.message, status: :unprocessable_entity) }
    end
  end

  # Validation (pending → confirmed) + notification au client.
  #
  # Créneau DÉJÀ PASSÉ (Michael 2026-10-01) : tant que les porteurs ne valident
  # pas eux-mêmes, l'admin régularise après coup. Valider, c'est alors constater
  # que l'activité a eu lieu — on pose la tenue dans la foulée, et on ne prévient
  # pas le client d'une confirmation qui n'a plus d'objet.
  def confirm
    after_the_fact = !@booking.slot_in_the_future?
    from_stay = params[:from] == "stay"
    ExperienceBooking.transaction do
      @booking.confirm!
      # Portée à plusieurs sans personne désignée : on valide, et elle attend
      # dans « À confirmer » qu'on dise qui l'a animée.
      @booking.mark_held!(by: current_user&.human) if after_the_fact && !@booking.performer_missing?
    end
    refresh_stay_totals!(@booking.stay)

    if after_the_fact && !@booking.held?
      notice = "Activité « #{@booking.experience.name} » validée. Il reste à dire qui l'a animée, dans « À confirmer »."
    elsif after_the_fact
      notice = "Activité « #{@booking.experience.name} » validée : elle a eu lieu."
    elsif from_stay && !@booking.tell_customer?
      notice = "Activité « #{@booking.experience.name} » confirmée#{told(@booking)}."
    else
      ActivitySelectionMailer.booking_confirmed(@booking).deliver_later
      notice = "Activité « #{@booking.experience.name} » confirmée. Le client est prévenu."
    end

    # Depuis la fiche séjour : on rafraîchit activités ET montants en place.
    if from_stay
      respond_to do |format|
        format.html { redirect_to stay_path(@booking.stay), notice: notice }
        format.json { render_sheet(@booking.stay, notice: notice) }
      end
      return
    end
    # Epic #244 : sans durée en heures, aucune rémunération n'a pu être figée.
    # On le dit tout de suite — c'est réparable en une saisie, et découvert au
    # relevé trimestriel ce serait trop tard.
    if @booking.carrier_fee_missing?
      redirect_to experience_bookings_path,
                  notice: notice,
                  alert: "Aucune rémunération n'a pu être calculée : l'activité n'a pas de durée en heures. " \
                         "Complète-la sur la fiche de l'activité, puis relance `rake activities:backfill_carrier_fees`."
    else
      redirect_to experience_bookings_path, notice: notice
    end
  end

  # Qui a tenu la prestation et combien on lui doit (Michael, 2026-10-13 : une
  # activité a un porteur principal, d'autres peuvent la tenir). Geste de
  # l'équipe : un porteur ne fixe ni sa propre rémunération ni celle d'un autre.
  def payout
    if current_user&.restricted_to_own_activities?
      return redirect_to(experience_booking_path(@booking), alert: "Ce réglage est réservé à l'équipe.")
    end

    if @booking.update(payout_params)
      redirect_to experience_booking_path(@booking), notice: "Rémunération enregistrée."
    else
      redirect_to experience_booking_path(@booking), alert: @booking.errors.full_messages.to_sentence
    end
  end

  # Formulaire de refus (raison obligatoire).
  def new_refusal
    slot = @booking.experience_availability
    render inertia: {
      booking: { name: @booking.experience.name, date: helpers.l(slot.available_on, format: "%-d %B %Y"),
                 time: slot.time_label, participants: @booking.participants, client: @booking.stay.customer.name },
      urls: { submit: refuse_experience_booking_path(@booking), board: experience_bookings_path }
    }
  end

  # Application du refus (pending → refused) + notification au client avec la
  # raison et une invitation à re-choisir un créneau.
  def refuse
    @booking.refuse!(params.dig(:experience_booking, :refusal_reason).to_s)
    ActivitySelectionMailer.booking_refused(@booking).deliver_later
    redirect_to experience_bookings_path,
                notice: "Activité « #{@booking.experience.name} » refusée. Le client est prévenu."
  rescue ActiveRecord::RecordInvalid
    redirect_to new_refusal_experience_booking_path(@booking),
                inertia: { errors: { refusal_reason: "Une raison est nécessaire pour refuser." } }
  end

  private

  def awaiting_outcome_scope
    ExperienceBooking.for_user(current_user).awaiting_outcome
  end

  def load_scoped_booking
    @booking = ExperienceBooking.for_user(current_user).find(params[:id])
  rescue ActiveRecord::RecordNotFound
    # Réservation inexistante OU hors du périmètre du porteur : même réponse,
    # on ne divulgue pas l'existence de la réservation d'un autre porteur.
    respond_to do |format|
      format.html { redirect_to experience_bookings_path, alert: "Réservation introuvable." }
      format.json { render_out_of_scope_booking }
      format.any  { head :not_found }
    end
  end

  # Depuis la modale séjour, un porteur VOIT toutes les activités du séjour mais
  # n'agit que sur les siennes. Un `head :not_found` sans corps y passait pour un
  # bouton mort (Michael 2026-09-08) : on rend le panneau — que la modale affiche
  # déjà, rien n'est divulgué — avec l'explication. Un id inexistant reste un 404
  # nu, comme avant.
  def render_out_of_scope_booking
    # Un compte CLOISONNÉ n'a pas accès à la fiche séjour : lui rendre les
    # panneaux lui livrerait les activités ET les paiements — total, encaissé,
    # solde dû — d'un séjour qu'il ne peut pas ouvrir. Il n'atteint d'ailleurs
    # jamais cette branche depuis l'interface, la modale séjour lui étant
    # fermée : seul un appel direct y mène. Le message amical reste pour les
    # comptes qui, eux, voient déjà ce séjour.
    return head :not_found if current_user&.restricted_to_experiences?

    stay = ExperienceBooking.with_visible_stay.find_by(id: params[:id])&.stay
    return head :not_found unless stay

    render_sheet(stay,
                 alert: "Cette activité est portée par quelqu'un d'autre : seul son porteur " \
                              "(ou l'accueil) peut la modifier.",
                       status: :not_found)
  end

  # Vide = le porteur de l'activité. Désigner le porteur lui-même revient au
  # même : on ne garde un nom que s'il diffère.
  def payout_params
    attrs = params.require(:experience_booking).permit(:performed_by_id, :effective_duration, :carrier_fee).to_h
    attrs["performed_by_id"] = nil if attrs["performed_by_id"].to_s == @booking.experience&.human_id.to_s
    attrs["performed_by_id"] = attrs["performed_by_id"].presence
    attrs
  end

  def create_params
    params.fetch(:experience_booking, {}).permit(:experience_id, :available_on, :starts_at, :participants, :status, :performed_by_id)
  end

  # L'équipe passe outre la capacité en connaissance de cause (décision Michael
  # 2026-08-21) : les canaux client, eux, restent bornés.
  def add_booking!(experience)
    ExperienceBooking.transaction do
      slot = Activities::GroupSlot.find_or_create!(experience: experience, date: create_params[:available_on],
                                                   starts_at: create_params[:starts_at], participants: create_params[:participants])
      booking = @stay.experience_bookings.new(experience_availability: slot, participants: create_params[:participants],
                                              status: chosen_status, capacity_override: true)
      booking.performed_by = booking.performer_among_carriers(create_params[:performed_by_id]) if experience.shared?
      booking.tap(&:save!)
    end
  end

  def told(booking)
    return if booking.pending?

    booking.tell_customer? ? ", le client est prévenu" : ", le client n'est pas prévenu"
  end

  def refusal(error, default)
    message = error.respond_to?(:record) ? error.record&.errors&.full_messages&.to_sentence : error.message
    message.presence || default
  end

  # La fiche du séjour, sur place ou en page. `any` : le statut nu rendu à un
  # appel qui ne demande ni l'une ni l'autre.
  def respond_with_stay(stay, notice: nil, alert: nil, any: nil)
    message = { notice: notice, alert: alert }.compact
    respond_to do |format|
      format.html { redirect_to stay_path(stay), message }
      format.json { render_sheet(stay, **message, status: alert ? :unprocessable_entity : :ok) }
      format.any  { head any } if any
    end
  end

  # Statut initial choisi par l'admin, borné aux deux seules valeurs légitimes à
  # la création (Phase 6, AC-2). Un `refused`/`cancelled` ne se POSE jamais à la
  # création : le refus passe par le flux Phase 2 (raison obligatoire), le retrait
  # par `destroy`. À défaut de choix explicite, on retombe sur `pending`.
  def chosen_status
    requested = create_params[:status].to_s
    ExperienceBooking::ADMIN_CREATABLE_STATUSES.include?(requested) ? requested : "pending"
  end

  # Édition : nombre de participants (formulaire admin Phase 6) et/ou toggle de
  # statut historique (Phase 1, statut au premier niveau des params).
  def booking_update_params
    attrs = {}
    attrs[:status] = params[:status] if params.key?(:status)
    if params[:experience_booking].present?
      attrs.merge!(params.require(:experience_booking).permit(:participants, :effective_duration, :performed_by_id).to_h.symbolize_keys)
    end
    # La durée fait la rémunération : comme `payout`, c'est un geste de l'équipe.
    attrs = attrs.except(:effective_duration, :performed_by_id) if current_user&.restricted_to_own_activities?
    attrs[:performed_by_id] = attrs[:performed_by_id].presence if attrs.key?(:performed_by_id)
    attrs
  end

  # Le jour et l'heure, quand la fiche du séjour les renvoie. Geste de l'équipe.
  def new_time
    return if current_user&.restricted_to_own_activities?

    asked = params.fetch(:experience_booking, {}).permit(:available_on, :starts_at)
    { date: asked[:available_on], starts_at: asked[:starts_at] } if asked.key?(:available_on) && asked.key?(:starts_at)
  end

  # Ce qui a été enregistré, durée et rémunération comprises : une durée
  # raccourcie change ce que touche le porteur, autant le voir tout de suite.
  def update_notice(moved: false)
    duree = @booking.effective_duration
    duree = "#{duree} (durée standard #{ExperienceBooking.format_duration(@booking.standard_duration_minutes)})" if @booking.duration_adjusted?
    morceaux = ["#{@booking.participants} participant(s)"]
    morceaux << duree if duree
    morceaux << "animée par #{@booking.carrier.name}" if @booking.experience.shared? && @booking.carrier
    if @booking.carrier_fee_cents
      morceaux << "porteur : #{helpers.humanized_money_with_symbol(Money.new(@booking.carrier_fee_cents, 'EUR'))}"
    end
    slot = @booking.experience_availability
    morceaux.unshift("le #{helpers.l(slot.available_on, format: '%-d %B')} à #{slot.time_label}") if moved
    "Activité enregistrée : #{morceaux.join(' · ')}.#{' Le client n\'est pas prévenu du changement.' if moved && @booking.confirmed?}"
  end

  # Toute mutation d'activité recalcule le TOTAL du séjour (activités actives
  # incluses — Phase 1) PUIS le statut de paiement, adossé à l'EXIGIBLE (Phase 3).
  # Un `confirmed` ajouté augmente l'exigible ; un `pending` non ; un retrait le
  # baisse — le statut de paiement suit en conséquence.
  def refresh_stay_totals!(stay)
    stay.recompute_aggregates!
    stay.set_payment_status
  end

  def deny_out_of_scope
    respond_to do |format|
      format.html { redirect_to stay_path(@stay), alert: "Activité introuvable." }
      format.json { render_sheet(@stay, alert: "Activité introuvable.", status: :not_found) }
      format.any  { head :not_found }
    end
  end
end
