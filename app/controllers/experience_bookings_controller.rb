# Canal ADMIN de validation des activités (epic #55, Phase 2) et CRUD admin
# d'une activité sur un séjour (epic #55, Phase 6).
#
# Scoping d'autorisation : un compte « accès restreint aux activités » ne voit
# et n'agit que sur les `ExperienceBooking` de ses propres `Experience` ;
# l'équipe et l'accueil voient tout (cf. `User#restricted_to_own_activities?`).
# Toute la règle est centralisée dans `ExperienceBooking.for_user` (édition /
# suppression / validation) et `ExperienceAvailability.for_user` (création) — on
# charge TOUJOURS via ces portées, si bien qu'un porteur restreint qui cible
# l'ID d'une réservation ou d'un créneau d'un autre porteur obtient un 404 / un
# refus (jamais une action réussie hors périmètre).
class ExperienceBookingsController < BaseController
  access_section :events
  before_action :load_scoped_booking,
                only: [:show, :update, :destroy, :restore, :confirm, :new_refusal, :refuse, :record_outcome, :payout]

  def index
    @awaiting_outcome_count = awaiting_outcome_scope.count
    if current_user&.new_interface?
      board = ExperienceBookings::Board.new(scope: ExperienceBooking.for_user(current_user), view: params[:vue])
      return render "experience_bookings/v2/index", locals: { board: board }
    end

    @experience_bookings = ExperienceBooking.for_user(current_user)
                                            .includes(:performed_by, experience_availability: { experience: :human }, stay: :customer)
                                            .order(created_at: :desc)
                                            .limit(100)
  end

  # La fiche admin d'UNE réservation (epic #242, phase 4). Elle n'existait pas :
  # une réservation ne vivait que dans la liste et dans la modale du séjour, donc
  # rien à quoi accrocher un fil de commentaires, et aucune adresse vers laquelle
  # pointer une notification. Le scoping `for_user` s'applique comme partout —
  # un porteur ne voit que ses créneaux.
  def show; end

  # « À confirmer » (epic #244, phase 2) : ce qui a été confirmé, est passé, et
  # n'a pas encore dit s'il a eu lieu.
  #
  # Un porteur n'y voit que ses créneaux ; un admin global voit tout et peut
  # trancher en masse — après une saison, la file se solde en un geste, pas en
  # quarante clics.
  def outcomes
    @bookings = awaiting_outcome_scope
                .includes(experience_availability: :experience, stay: :customer)
                .order("experience_availabilities.available_on ASC, experience_availabilities.starts_at ASC")
                .to_a
    @bulk_allowed = current_user&.global_admin?
  end

  # Un verdict sur UNE réservation.
  def record_outcome
    @booking.record_outcome!(params[:outcome], by: current_user&.human)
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

  # Ajout admin d'une activité SUR un séjour donné (epic #55, Phase 6).
  # L'admin choisit un créneau (`ExperienceAvailability`), un nombre de
  # participants et le STATUT INITIAL :
  #   * `pending`   → à valider par le porteur : entre dans le flux de validation
  #     normal (Phase 2) — la réservation apparaît dans l'index du porteur et
  #     n'est PAS encore exigible (Phase 3) ;
  #   * `confirmed` → déjà validé par l'admin : court-circuite la validation
  #     porteur (la réservation n'est jamais « à valider ») et devient
  #     immédiatement exigible au solde (Phase 3).
  # Le créneau est chargé via `ExperienceAvailability.for_user` : un porteur ne
  # peut ajouter que sur SES propres activités.
  def create
    @stay = Stay.find(params[:stay_id])
    availability = ExperienceAvailability.for_user(current_user)
                                         .find_by(id: create_params[:experience_availability_id])

    # Créneau hors périmètre du porteur OU inexistant : même réponse, on ne
    # divulgue pas l'existence du créneau d'un autre porteur.
    return deny_out_of_scope unless availability

    booking = @stay.experience_bookings.new(
      experience_availability: availability,
      participants: create_params[:participants],
      status: chosen_status
    )
    # L'équipe passe outre la capacité en connaissance de cause (décision
    # Michael 2026-08-21) : les canaux client, eux, restent bornés.
    booking.capacity_override = true

    if booking.save
      refresh_stay_totals!(@stay)
      # Une activité posée « déjà validée » entre AUSSITÔT dans le solde dû : le
      # client l'apprend par mail, pas en relisant sa page (décision Michael
      # 2026-08-21). Posée « à valider », elle suivra le flux du porteur, dont la
      # validation porte déjà sa propre notification.
      ActivitySelectionMailer.booking_added_by_team(booking).deliver_later if booking.confirmed?

      notice = "Activité « #{availability.experience.name} » ajoutée au séjour."
      respond_to do |format|
        format.turbo_stream { render_stay_panels(@stay, notice: notice) }
        format.html { redirect_to stay_path(@stay), notice: notice }
      end
    else
      alert = booking.errors.full_messages.to_sentence.presence || "Ajout impossible."
      respond_to do |format|
        format.turbo_stream { render_stay_panels(@stay, alert: alert, status: :unprocessable_entity) }
        format.html { redirect_to stay_path(@stay), alert: alert }
      end
    end
  end

  # Édition du nombre de participants et de la durée effective d'une activité
  # (Phase 6 ; durée : Michael 2026-10-23) — et toggle
  # historique de statut (Phase 1), conservé. Le modèle interdit de passer en
  # `refused` sans raison. Toute modification recalcule le total du séjour.
  def update
    @booking.capacity_override = true

    if @booking.update(booking_update_params)
      refresh_stay_totals!(@booking.stay)
      respond_to do |format|
        format.turbo_stream { render_stay_panels(@booking.stay, notice: update_notice) }
        format.html { redirect_to stay_path(@booking.stay), notice: "Activité mise à jour." }
        format.any  { head :ok }
      end
    else
      alert = @booking.errors.full_messages.to_sentence.presence || "Modification impossible."
      respond_to do |format|
        format.turbo_stream { render_stay_panels(@booking.stay, alert: alert, status: :unprocessable_entity) }
        format.html { redirect_to stay_path(@booking.stay), alert: alert }
        format.any  { head :unprocessable_entity }
      end
    end
  end

  # Retrait d'une activité d'un séjour (Phase 6). `ExperienceBooking` n'a pas de
  # soft-deletion propre : on bascule en `cancelled` (exclu du scope `active` et
  # donc du total — cf. `Stay#recompute_aggregates!`). PaperTrail garde la trace.
  def destroy
    @booking.update!(status: "cancelled")
    refresh_stay_totals!(@booking.stay)
    notice = "Activité « #{@booking.experience.name} » retirée du séjour."
    respond_to do |format|
      format.turbo_stream { render_stay_panels(@booking.stay, notice: notice) }
      format.html { redirect_to stay_path(@booking.stay), notice: notice }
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
      format.turbo_stream { render_stay_panels(@booking.stay, notice: notice) }
      format.html { redirect_to stay_path(@booking.stay), notice: notice }
    end
  rescue ExperienceBooking::NotRestorable, ActiveRecord::RecordInvalid => e
    respond_to do |format|
      format.turbo_stream { render_stay_panels(@booking.stay, alert: e.message, status: :unprocessable_entity) }
      format.html { redirect_to stay_path(@booking.stay), alert: e.message }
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
    ExperienceBooking.transaction do
      @booking.confirm!
      @booking.mark_held!(by: current_user&.human) if after_the_fact
    end
    refresh_stay_totals!(@booking.stay)

    if after_the_fact
      notice = "Activité « #{@booking.experience.name} » validée : elle a eu lieu."
    else
      ActivitySelectionMailer.booking_confirmed(@booking).deliver_later
      notice = "Activité « #{@booking.experience.name} » confirmée. Le client est prévenu."
    end

    # Depuis la fiche séjour : on rafraîchit activités ET montants en place.
    if params[:from] == "stay"
      respond_to do |format|
        format.turbo_stream { render_stay_panels(@booking.stay, notice: notice) }
        format.html { redirect_to stay_path(@booking.stay), notice: notice }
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
  end

  # Application du refus (pending → refused) + notification au client avec la
  # raison et une invitation à re-choisir un créneau.
  def refuse
    @booking.refuse!(params.dig(:experience_booking, :refusal_reason).to_s)
    ActivitySelectionMailer.booking_refused(@booking).deliver_later
    redirect_to experience_bookings_path,
                notice: "Activité « #{@booking.experience.name} » refusée. Le client est prévenu."
  rescue ActiveRecord::RecordInvalid
    flash.now[:alert] = "Merci d'indiquer une raison pour le refus."
    render :new_refusal, status: :unprocessable_entity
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
      format.turbo_stream { render_out_of_scope_booking }
      format.html { redirect_to experience_bookings_path, alert: "Réservation introuvable." }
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

    render_stay_panels(stay,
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
    params.fetch(:experience_booking, {}).permit(:experience_availability_id, :participants, :status)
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
      attrs.merge!(params.require(:experience_booking).permit(:participants, :effective_duration).to_h.symbolize_keys)
    end
    # La durée fait la rémunération : comme `payout`, c'est un geste de l'équipe.
    attrs.delete(:effective_duration) if current_user&.restricted_to_own_activities?
    attrs
  end

  # Ce qui a été enregistré, durée et rémunération comprises : une durée
  # raccourcie change ce que touche le porteur, autant le voir tout de suite.
  def update_notice
    duree = @booking.effective_duration
    duree = "#{duree} (durée standard #{ExperienceBooking.format_duration(@booking.standard_duration_minutes)})" if @booking.duration_adjusted?
    morceaux = ["#{@booking.participants} participant(s)"]
    morceaux << duree if duree
    if @booking.carrier_fee_cents
      morceaux << "porteur : #{helpers.humanized_money_with_symbol(Money.new(@booking.carrier_fee_cents, 'EUR'))}"
    end
    "Activité enregistrée : #{morceaux.join(' · ')}."
  end

  # Toute mutation d'activité recalcule le TOTAL du séjour (activités actives
  # incluses — Phase 1) PUIS le statut de paiement, adossé à l'EXIGIBLE (Phase 3).
  # Un `confirmed` ajouté augmente l'exigible ; un `pending` non ; un retrait le
  # baisse — le statut de paiement suit en conséquence.
  def refresh_stay_totals!(stay)
    stay.recompute_aggregates!
    stay.set_payment_status
  end

  # Une mutation d'activité change DEUX zones de la fiche séjour : la liste des
  # activités et les montants (total, encaissé, solde). Un simple redirect ne
  # remplace que la frame d'où part la soumission — l'admin voyait donc sa
  # nouvelle activité apparaître au-dessus d'un total resté faux jusqu'au
  # rechargement suivant. On répond en Turbo Stream pour rafraîchir les deux.
  #
  # `notice` / `alert` s'affichent DANS la frame des activités : la modale est un
  # <dialog> en top-layer, un flash du layout resterait sous son voile — et un
  # remplacement à l'identique (même nombre de participants) passait pour un
  # clic sans effet. Turbo applique un flux même en 404/422 : l'échec est donc
  # visible lui aussi, là où `head` laissait l'écran muet.
  def render_stay_panels(stay, notice: nil, alert: nil, status: :ok)
    @stay = stay.reload
    @assignable_availabilities = ExperienceAvailability.assignable_for(current_user, @stay)

    render turbo_stream: [
      turbo_stream.replace("stay_#{@stay.id}_activities") do
        render_to_string(partial: "stays/activities", locals: { notice: notice, alert: alert })
      end,
      turbo_stream.replace("stay_#{@stay.id}_payments") { render_to_string(partial: "stays/payments_panel") }
    ], status: status
  end

  def deny_out_of_scope
    respond_to do |format|
      format.turbo_stream { render_stay_panels(@stay, alert: "Créneau introuvable.", status: :not_found) }
      format.html { redirect_to stay_path(@stay), alert: "Créneau introuvable." }
      format.any  { head :not_found }
    end
  end

  def set_presenters
    @menu_presenter = Components::MenuPresenter.new(
      active_primary: "settings",
      active_secondary: "experiences"
    )
    @settings_view = true
  end
end
