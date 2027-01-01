class StaysController < InertiaController
  include StaySheetResponse

  # Section « Accueil » (Michael 2026-07-26) : ses pages affichent la
  # sous-navigation Séjours · Coworking · Reporting · Comptabilité, qui remplace
  # l'ancien dropdown de la barre principale.
  before_action :set_home_view
  before_action :set_stay, only: %i[edit update destroy update_status update_category update_invoice_status update_notes update_public_notes update_accounting_notes approve_change_request refuse_change_request send_confirmation_email pre_confirm create_pre_confirmation refuse create_refusal]

  # Index admin des séjours (epic #81) — le séjour devient le point d'entrée
  # unique. Tableau paginé (30/page) orienté GESTION des réservations et
  # paiements : contact, canal, dates + statut, composition compacte, et surtout
  # total / encaissé / reste dû exigible + statut de paiement.
  #
  # PAGINATION PAR TRIMESTRE (Michael 2026-07-26) — plus par nombre de lignes.
  # On ouvre sur le trimestre courant et on navigue ← →. Le trimestre est le SEUL
  # sélecteur de période : les anciennes pastilles « À venir / Passés » ont été
  # retirées, deux sélecteurs concurrents pouvant se contredire (« À venir » +
  # trimestre passé = liste vide sans raison lisible).
  # Volume : de 2 à 151 séjours par trimestre sur les données réelles, médiane 88
  # — tenable sur une page, d'où l'abandon de will_paginate.
  #
  # Les montants agrégés (encaissé, reste dû) sont calculés EN LOT par
  # `Stays::IndexAmounts` (aucun N+1 — voir le service).
  #
  # Recherche `?q=` (Michael 2026-07-26) : client (prénom/nom/email), nom du
  # groupe, mot dans la note interne — y compris les notes des bookables. Elle
  # s'applique AVANT `.includes` pour que les `.or` du service composent sur une
  # structure de jointures nue (cf. `Stays::Search`), et se combine aux pills.
  #
  # Filtres statut et « Solde à payer » (Michael 2026-10-15) : voir
  # `Stays::IndexFilter`. Ils s'appliquent au trimestre affiché, ou à toute la
  # période pendant une recherche.
  def index
    @filter  = Stays::IndexFilter.new(params)
    @query   = params[:q].to_s.strip
    # Une RECHERCHE porte sur TOUTE la période, pas sur le trimestre affiché :
    # chercher « Freya » sans savoir dans quel trimestre elle tombe est le cas
    # d'usage normal. La navigation trimestrielle s'efface donc pendant une
    # recherche (cf. la vue), sinon on ne trouverait que par hasard.
    @searching = @query.present?
    @quarter   = requested_quarter

    # Un NUMÉRO de séjour (« 718 ») ramène ce séjour seul, quels que soient le
    # statut ou le solde filtrés (Michael, 2026-10-19) : on sait
    # quel séjour on veut, les filtres le cacheraient pour rien.
    @stay_id_match = Stays::Search.stay_id(@query) if @searching

    scope  = @searching ? Stay.all : quarter_scope
    found  = @stay_id_match ? Stay.where(id: @stay_id_match) : @filter.apply_scopes(Stays::Search.new(scope, @query).call)
    @stays = found
             .includes(
               :customer,
               :meal_orders,
               { stay_items: :bookable },
               { experience_bookings: { experience_availability: :experience } }
             )
             .order(Arel.sql("arrival_date ASC NULLS LAST, id ASC"))

    # Agrégats monétaires de la page (encaissé + reste dû exigible) — calculés
    # AVANT décoration, sur les enregistrements préchargés, en une requête de
    # paiements pour toute la page.
    # Nombre de séjours par trimestre de l'ANNÉE affichée : le sélecteur peut
    # ainsi éteindre les trimestres vides plutôt que de laisser cliquer dans le
    # vide. Une seule requête agrégée, pas de chargement des séjours.
    counts = @searching ? {} : quarter_counts_for(@quarter.year)

    @amounts = Stays::IndexAmounts.new(@stays).call
    @stays   = @stays.select { |stay| @filter.keep?(stay, @amounts[stay.id]) } if @filter.balance_due? && !@stay_id_match
    render inertia: Stays::ListProps.new(view: helpers).index(
      StayDecorator.decorate_collection(@stays),
      amounts: @amounts, filter: @filter, query: @query, quarter: @quarter, counts: counts, number: @stay_id_match
    )
  end

  # La fiche d'un séjour (React) : la page pleine, ou ses données en JSON pour
  # le panneau ouvert depuis l'agenda, la liste, un client… (`StayModal`,
  # composant `StaySheet`).
  def show
    stay = Stay.find(params[:id])

    respond_to do |format|
      format.html do
        render inertia: {
          sheet: stay_sheet(stay),
          # Le fil de commentaires, sur la page seulement : le panneau reste un
          # aperçu, pas un lieu d'échange.
          thread: Comments::ThreadProps.new(commentable: stay, current_user: current_user, view: helpers).to_h
        }
      end
      format.json { render_sheet(stay) }
    end
  end

  # Vue admin Pôle Accueil — Stays récents filtrables par canal d'attribution
  # (source), pour observer la transition Tally → /reservation (AC-T2-23/24).
  # Protégée Devise via BaseController (préserve ISC-3).
  def recent
    source = params[:source].presence_in(Stay::SOURCES)
    stays = Stay.from_source(source).recent.includes(:customer, stay_items: :bookable).limit(100).decorate
    render inertia: Stays::ListProps.new(view: helpers).recent(stays, source: source)
  end

  # --- CRUD Séjour admin (epic #66, Phase 1) --------------------------------
  # Le séjour devient le point d'entrée de création composable côté admin
  # (hébergement + activités), en réutilisant `Reservations::Builder` en mode
  # admin (aucun Stripe, aucun email forcé, force-dispo, statut au choix).

  # Saisie rapide datée + duplication (epic #81, Phase 7). Le form NEW se
  # préremplit selon les params :
  #   - `duplicate_from` → reprise du séjour source (client + composition, sans
  #     dates ni paiement ni prix imposé), via `Stays::DuplicateService` ;
  #     avec `arrival_date`, la composition est recalée sur cette arrivée ;
  #   - `date`           → arrivée = date, départ = date + 1 (1 nuit, hébergement) ;
  #   - `date` + `space` → une ligne d'espace datée, SANS dates de séjour (journée
  #     sèche : composition d'espace légitime).
  def new
    @stay  = Stay.new(status: "pending")
    @draft = build_prefilled_draft
    # « Nouveau séjour pour Claire Dubois » depuis la palette ⌘K : le client
    # arrive présélectionné, comme pour une duplication.
    render inertia: form_props.new(customer_id: @duplicate_source ? @duplicate_source.customer_id : params[:customer_id],
                                   copy_of: @duplicate_source)
  end

  def create
    @draft  = build_draft
    builder = Reservations::Builder.new(
      draft:                @draft,
      admin:                true,
      status:               requested_status,
      source:               requested_source || "manual",
      platform:             requested_platform,
      price_override_cents: requested_price_override_cents,
      skip_availability:    force_availability?,
      create_initial_payment:       create_initial_payment?,
      initial_payment_amount_cents: initial_payment_amount_cents
    )

    if builder.run
      # Notes admin appliquées APRÈS la création : la note interne saisie est
      # CONCATÉNÉE avec l'éventuelle note auto du Builder (avertissement
      # multi-chiens) — on ne l'écrase jamais. La note publique est posée telle quelle.
      apply_admin_notes(builder.stay, merge_auto: true)
      apply_invoice_status(builder.stay)
      # Séjour créé DIRECTEMENT en `confirmed` (réservation prise au téléphone) :
      # le client n'a reçu aucun email du funnel, c'est donc ici — et une seule
      # fois — qu'il reçoit sa page de séjour.
      notify_confirmation(builder.stay)
      flash[:notice] = "Séjour créé."
      flash[:alert]  = combined_warning(builder)
      flash[:info]   = kitchen_warnings(builder.stay)
      redirect_out recent_stays_path
    else
      refuse_form new_stay_path, builder.error_message(default: "Le séjour n'a pas pu être créé.")
    end
  end

  def edit
    @draft = Stays::DraftReconstructor.new(@stay).to_draft
    render inertia: form_props.edit(return_to: stay_return_path(params[:return_to]) || stay_return_path(request.referer))
  end

  # Approbation d'une demande de modification client (issue #133). C'est ICI —
  # et nulle part avant — que le séjour change. La dispo est re-vérifiée, sauf
  # forçage explicite par l'équipe.
  def approve_change_request
    change_request = @stay.stay_change_requests.pending.find(params[:change_request_id])
    service = Stays::ApplyChangeRequest.new(
      change_request: change_request,
      user: current_user,
      force_availability: params[:force_availability].present?
    )

    if service.run
      StayChangeRequestMailer.customer_approved(change_request).deliver_later
      redirect_to stay_path(@stay), notice: "La modification a été appliquée."
    else
      redirect_to stay_path(@stay), alert: service.error_message
    end
  end

  # Refus d'une demande — le motif est OBLIGATOIRE, il part au client.
  def refuse_change_request
    change_request = @stay.stay_change_requests.pending.find(params[:change_request_id])
    reason = params[:refusal_reason].to_s.strip

    if reason.blank?
      return redirect_to stay_path(@stay), alert: "Un motif de refus est obligatoire."
    end

    change_request.update!(status: "refused", refusal_reason: reason)
    StayChangeRequestMailer.customer_refused(change_request).deliver_later
    redirect_to stay_path(@stay), notice: "La demande de modification a été refusée."
  end

  def update
    # Statut AVANT édition : l'email de confirmation ne part que sur la BASCULE
    # vers `confirmed`, jamais sur un simple ré-enregistrement du formulaire
    # d'un séjour déjà confirmé (cf. `Stays::ConfirmationNotifier`).
    was_confirmed = @stay.status == "confirmed"
    @draft  = build_draft
    updater = Stays::AdminUpdater.new(
      stay:                 @stay,
      draft:                @draft,
      status:               requested_status,
      source:               requested_source,
      platform:             requested_platform,
      price_override_cents: requested_price_override_cents,
      skip_availability:    force_availability?,
      user:                 current_user
    )

    if updater.run
      # À l'édition, le form préremplit les notes courantes : simple écrasement
      # (note interne texte brut + note publique ActionText), pas de concaténation.
      apply_admin_notes(@stay, merge_auto: false)
      apply_invoice_status(@stay)
      if was_confirmed
        # Séjour déjà confirmé : le client apprend ici l'activité qui s'y ajoute.
        updater.confirmed_activities.select(&:tell_customer?).each { |booking| ActivitySelectionMailer.booking_added_by_team(booking).deliver_later }
      else
        notify_confirmation(@stay)
      end
      flash[:notice] = "Séjour mis à jour."
      flash[:alert]  = combined_warning(updater)
      flash[:info]   = kitchen_warnings(@stay)
      # Souvent un écran d'une autre section, avec la fiche à rouvrir.
      redirect_out stay_return_path(params[:return_to]) || recent_stays_path
    else
      refuse_form edit_stay_path(@stay), updater.error_message(default: "Le séjour n'a pas pu être mis à jour.")
    end
  end

  # Le formulaire redemande ici, à chaque changement, les nuits libres et
  # le devis (`Stays::FormLive`). Rien n'est enregistré.
  # `exclude_stay_id` : le séjour modifié, dont les propres nuits sont libres.
  def quote
    live = Stays::FormLive.new(draft: build_draft, stay: Stay.find_by(id: params[:exclude_stay_id]))
    render json: camelize_props(live.to_h)
  end

  # Action rapide depuis la modale du calendrier (issue #76) : bascule pending ↔
  # confirmed sans ouvrir le form d'édition. Propage le statut aux réservables
  # pour garder le veto de dispo cohérent (cf. `Stays::QuickStatusUpdater`).
  # La fiche se met à jour sur place (`StaySheetResponse`).
  def update_status
    # `notify_customer` n'arrive que de la modale « séjour passé » ; absent, le
    # notifier garde la main (cf. `Stays::QuickStatusUpdater`).
    notify = params.key?(:notify_customer) ? ActiveModel::Type::Boolean.new.cast(params[:notify_customer]) : nil
    updater = Stays::QuickStatusUpdater.new(stay: @stay, status: params[:status], notify_customer: notify)
    ok = updater.run
    message = ok ? "Statut mis à jour." : updater.error_message

    respond_with_sheet(@stay, **(ok ? { notice: message } : { alert: message }), fallback: recent_stays_path)
  end

  # Renvoi MANUEL de l'email « votre séjour est confirmé » (Malau, 2026-08-20).
  # Le filet quand le client dit « je n'ai rien reçu » ou a changé d'adresse :
  # `force: true` passe outre `confirmation_email_sent_at` ET la borne « séjour
  # déjà terminé ». Les garde-fous qui restent sont ceux qui protègent d'un
  # envoi ABSURDE : séjour non confirmé, sans email, ou rattaché à un
  # fourre-tout. Même réponse que `#update_status` : la fiche se rafraîchit sur
  # place, et l'horodatage d'envoi s'y met à jour.
  def send_confirmation_email
    notifier = Stays::ConfirmationNotifier.new(stay: @stay, force: true)
    sent = notifier.run
    message = sent ? "Email de confirmation envoyé à #{@stay.customer.email}." : notifier.skip_reason

    respond_with_sheet(@stay, **(sent ? { notice: message } : { alert: message }), fallback: recent_stays_path)
  end

  # --- Pré-confirmation par le Pôle Accueil (issue #215) --------------------
  # L'acompte n'est plus demandé à la soumission du funnel : il l'est ICI, après
  # qu'un humain a regardé la demande. L'action est donc en DEUX temps — un écran
  # qui montre le total et propose un montant, puis l'envoi. Le montant est
  # ajustable : 50 % n'est qu'un préremplissage, l'équipe décide.

  def pre_confirm
    render inertia: Stays::DecisionProps.new(stay: @stay, view: helpers).pre_confirm
  end

  def create_pre_confirmation
    service = Stays::PreConfirmer.new(stay: @stay, amount_cents: pre_confirmation_amount_cents)

    if service.run
      message = "Séjour pré-confirmé. Demande d'acompte envoyée à #{@stay.customer.email}."
      # L'email peut avoir échoué SANS annuler la pré-confirmation (envoi hors
      # transaction) : on le dit plutôt que de laisser croire à un envoi réussi.
      redirect_to stay_path(@stay), (service.email_error ? { alert: service.email_error } : { notice: message })
    else
      redirect_to pre_confirm_stay_path(@stay), inertia: { errors: { deposit_amount: service.error_message } }
    end
  end

  # --- Refus d'une demande par le Pôle Accueil (Michael 2026-09-08) ---------
  # Le pendant du « oui » ci-dessus. Deux temps, comme la pré-confirmation : un
  # écran qui rappelle le séjour et exige un MOTIF, puis son application.
  # « Annuler le séjour » n'écrit rien au client ; refuser, si — c'est toute la
  # différence entre les deux boutons.

  def refuse
    render inertia: Stays::DecisionProps.new(stay: @stay, view: helpers).refuse
  end

  def create_refusal
    service = Stays::Refuser.new(stay: @stay, reason: params[:refusal_reason], by: current_user)

    if service.run
      # Trois issues distinctes, trois messages : l'équipe doit savoir si le
      # client a réellement été prévenu. Annoncer « le client est prévenu » sur
      # un séjour sans email (ou fourre-tout) serait un mensonge tranquille.
      if service.email_error
        redirect_to stay_path(@stay), alert: service.email_error
      elsif service.email_recipient
        redirect_to stay_path(@stay), notice: "Demande refusée, le client est prévenu (#{service.email_recipient})."
      else
        redirect_to stay_path(@stay),
                    alert: "Demande refusée. AUCUN email n'a pu être envoyé (client sans adresse ou fourre-tout) — préviens-le autrement."
      end
    else
      redirect_to refuse_stay_path(@stay), inertia: { errors: { refusal_reason: service.error_message } }
    end
  end

  # Changement rapide de catégorie depuis la modale séjour (Michael 2026-07-21),
  # sans ouvrir le form d'édition. Une valeur vide retire la
  # catégorie ; une valeur hors liste est refusée par la validation du modèle.
  #
  # DEUX APPELANTS, deux réponses (discriminées par `from`) :
  #   - fiche séjour (défaut) : la fiche entière à jour ;
  #   - liste des séjours (`from=index`) : retour à la liste, filtres compris.
  def update_category
    category = params.dig(:stay, :category).presence
    ok = @stay.update(category: category)
    error = @stay.errors.full_messages.to_sentence.presence || "Catégorie invalide."

    if params[:from] == "index"
      return redirect_back_or_to(stays_path, status: :see_other, **(ok ? { notice: "Catégorie mise à jour." } : { alert: error }))
    end

    respond_with_sheet(@stay, **(ok ? { notice: "Catégorie mise à jour." } : { alert: error }))
  end

  # Statut de facturation changé depuis la section « Comptabilité » de la modale
  # (Michael, 2026-10-19). Mêmes valeurs que le formulaire d'édition : vide =
  # « Non requise », qui arrive aussi en `none` (la liste cherchable de la modale
  # ne montre pas d'option vide). La fiche entière revient, l'étiquette
  # de facture de l'en-tête suit donc le choix.
  def update_invoice_status
    submitted = params.dig(:stay, :invoice_status).to_s
    submitted = "" if submitted == "none"
    ok = submitted.blank? || Stay::INVOICE_STATUSES.key?(submitted)
    ok &&= @stay.update(invoice_status: submitted.presence)

    respond_with_sheet(@stay, **(ok ? { notice: "Statut de facturation mis à jour." } : { alert: "Statut de facturation invalide." }))
  end

  # Note INTERNE éditée depuis la modale séjour (Michael 2026-07-26). N'écrit QUE
  # `internal_notes` — jamais la note publique, jamais la composition. Une note
  # vidée efface la note, ce qui est un usage légitime.
  #
  # Depuis l'issue #313 le champ est un éditeur de texte riche : vidé, il ne
  # renvoie PAS une chaîne vide mais du HTML creux (`<div><br></div>`). D'où le
  # test de vacuité sur le texte extrait, sans lequel « effacer la note » la
  # remplirait de balises invisibles.
  #
  # NB : les notes portées par les bookables historiques (Booking/SpaceBooking)
  # restent en lecture seule, elles appartiennent à la réservation d'origine.
  def update_notes
    submitted = params.dig(:stay, :internal_notes).to_s
    @stay.update(internal_notes: Stays::InternalNote.present?(submitted) ? submitted : nil)
    respond_with_sheet @stay, notice: "Note enregistrée."
  end

  # Note POUR LE CLIENT, affichée sur sa page web (Michael, 2026-12-22) : même
  # mécanique. N'écrit QUE `public_notes`, n'envoie rien.
  def update_public_notes
    submitted = params.dig(:stay, :public_notes).to_s
    @stay.update(public_notes: Stays::InternalNote.present?(submitted) ? submitted : nil)
    respond_with_sheet @stay, notice: "Note pour le client enregistrée."
  end

  # Note COMPTABLE de la section « Comptabilité » de la modale (Michael,
  # 2026-10-19) : même mécanique que la note interne. N'écrit
  # QUE `accounting_notes`.
  def update_accounting_notes
    submitted = params.dig(:stay, :accounting_notes).to_s
    @stay.update(accounting_notes: Stays::InternalNote.present?(submitted) ? submitted : nil)
    respond_with_sheet @stay, notice: "Note comptable enregistrée."
  end

  # Suppression = soft-delete (soft_deletion + PaperTrail), jamais de hard destroy.
  # Déléguée à `Stays::DestroyService` : le soft-delete du Stay ne cascade PAS sur
  # ses bookables (Booking/SpaceBooking/Camping/Van) — le service les soft-delete
  # explicitement pour qu'AUCUNE occupation (chambres, espaces) ne survive au
  # calendrier ni au veto de dispo (issue #99). Les paiements sont conservés.
  #
  # Retour (Michael, 2026-10-19) : la vue d'où l'édition a été ouverte, comme
  # après enregistrement, sans ce qui pointe vers le séjour supprimé — sa modale
  # (`open_stay`) et ses propres pages n'existent plus.
  def destroy
    Stays::DestroyService.new(stay: @stay).run
    back = stay_return_path(params[:return_to], drop: %w[open_stay])
    back = nil if back&.match?(%r{\A/stays/#{@stay.id}(/|\?|\z)})
    redirect_out back || recent_stays_path, notice: "Séjour supprimé."
  end

  # --- Fusion de séjours depuis le calendrier (epic #81, Phase 2) -----------
  # Trois réponses JSON (`Stays::MergeProps`), pour la fenêtre de fusion de
  # l'agenda et de la fiche client. Aucune vérité n'est recalculée à l'écran.

  # Lequel garder : les séjours choisis, avec une suggestion motivée.
  def merge_setup
    stays = load_merge_stays
    return render_merge_guard if stays.size < 2

    render json: camelize_props(merge_props.setup(stays))
  end

  # Ce que donnera la fusion, sans rien écrire. Reçoit `target_id` + `stay_ids[]`.
  def merge_preview
    stays = load_merge_stays
    return render_merge_guard if stays.size < 2

    target = resolve_merge_target(stays)
    return render_merge_guard(message: "Le séjour à garder ne fait pas partie de la sélection.") if target.nil?

    render json: camelize_props(merge_props.preview(target: target, sources: stays - [target]))
  end

  # La fusion (Stays::MergeService), puis l'adresse où aller ; le message attend
  # en flash. En cas d'échec, l'aperçu revient avec l'erreur (422).
  def merge
    stays = load_merge_stays
    return render_merge_guard if stays.size < 2

    target = resolve_merge_target(stays)
    return render_merge_guard(message: "Le séjour à garder ne fait pas partie de la sélection.") if target.nil?
    sources = stays - [target]

    service = Stays::MergeService.new(target: target, sources: sources)
    if service.run
      target.reload
      flash[:notice] = merge_success_message(target, sources)
      render json: { redirect: merge_redirect_url(target) }
    else
      render json: camelize_props(merge_props.preview(target: target, sources: sources, error: service.error_message)),
             status: :unprocessable_entity
    end
  end

  private

  # Relation de base de l'index selon le filtre actif. « À venir » / « Passés »
  # réutilisent les scopes du modèle (qui portent DÉJÀ leur propre tri utile :
  # arrivée asc pour l'à-venir, arrivée desc pour le passé). « Tous » (défaut) :
  # arrivée la plus récente/future d'abord — les séjours sans date d'arrivée
  # (activités/repas seuls) rejetés en fin de liste, tri stable sur l'id.
  # Trimestre demandé, borné à des valeurs saines. Toute entrée fantaisiste
  # retombe sur le trimestre courant plutôt que de lever.
  def requested_quarter
    year    = params[:year].to_i
    quarter = params[:quarter].to_i
    return Date.current.beginning_of_quarter unless year.between?(2000, 2100) && quarter.between?(1, 4)

    Date.new(year, (quarter - 1) * 3 + 1, 1)
  end

  # => { 1 => 12, 2 => 151, 3 => 102, 4 => 41 } pour l'année donnée.
  # Les comptes suivent les filtres actifs : un trimestre sans séjour filtré
  # s'éteint, au lieu d'annoncer un nombre qui mènerait à une liste vide.
  def quarter_counts_for(year)
    debut = Date.new(year, 1, 1)
    scope = @filter.apply_scopes(Stay.where(arrival_date: debut..debut.end_of_year))
    unless @filter.balance_due?
      return scope.group(Arel.sql("EXTRACT(QUARTER FROM arrival_date)"))
                  .count
                  .transform_keys(&:to_i)
    end

    # Le solde ne se compte pas en SQL (cf. `Stays::IndexFilter`) : on calcule
    # les montants de l'année en lot, une requête de paiements pour toutes.
    stays   = scope.includes(*Stays::IndexFilter::AMOUNT_PRELOADS).to_a
    amounts = Stays::IndexAmounts.new(stays).call
    stays.select { |stay| @filter.keep?(stay, amounts[stay.id]) }
         .group_by { |stay| ((stay.arrival_date.month - 1) / 3) + 1 }
         .transform_values(&:size)
  end

  # Séjours du trimestre affiché, PLUS ceux sans date d'arrivée : ces derniers
  # n'appartiennent à aucun trimestre et disparaîtraient sinon complètement de
  # l'index. Il n'y en a aucun en base aujourd'hui — c'est un garde-fou.
  def quarter_scope
    Stay.where(arrival_date: @quarter..@quarter.end_of_quarter)
        .or(Stay.where(arrival_date: nil))
  end

  # Draft de préremplissage du form NEW (epic #81, Phase 7). Trois cas, dans
  # l'ordre de priorité : duplication d'un séjour, saisie datée d'un espace,
  # saisie datée d'un hébergement. À défaut, un draft vierge.
  def build_prefilled_draft
    if (source = duplicate_source)
      # Nouvelle arrivée choisie : toute la composition s'y recale (voir le
      # service). Sans elle, le formulaire s'ouvre sans dates et rappelle cette
      # page dès qu'une arrivée est choisie.
      @duplicate_source  = source
      return Stays::DuplicateService.call(stay: source, arrival_date: parse_form_date(params[:arrival_date]))
    end

    date = parse_form_date(params[:date])
    return Reservations::Draft.new if date.nil?

    if params[:space].present?
      # Espace en journée sèche : une ligne d'espace datée, aucune date de séjour.
      Reservations::Draft.new(halls: [{ date: date.iso8601 }])
    else
      # Hébergement : arrivée = date, départ = lendemain (1 nuit par défaut).
      Reservations::Draft.new(arrival_date: date.iso8601, departure_date: (date + 1).iso8601)
    end
  end

  # Séjour source d'une duplication (`duplicate_from`). nil si absent ou introuvable.
  def duplicate_source
    id = params[:duplicate_from]
    return nil if id.blank?
    Stay.find_by(id: id)
  end

  # Séjours candidats à la fusion, préchargés pour éviter les N+1 des aperçus.
  def load_merge_stays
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
  def resolve_merge_target(stays)
    return stays.min_by(&:id) if params[:target_id].blank?

    stays.find { |s| s.id == params[:target_id].to_i }
  end

  # Garde-fou serveur : moins de 2 séjours résolus = fusion impossible (422).
  def render_merge_guard(message: "Choisis au moins deux séjours à fusionner.")
    render json: { error: message }, status: :unprocessable_entity
  end

  def merge_props = Stays::MergeProps.new(view: helpers)

  # Destination après la fusion : la page d'où elle a été demandée (`return_url`,
  # la fiche client), sinon l'agenda au mois du séjour gardé. STRICTEMENT un
  # chemin interne (commence par « / » mais pas « // », ni schéma ni hôte).
  def merge_redirect_url(target)
    default = root_path(date: target.arrival_date&.strftime("%Y-%m-%d"))
    raw = params[:return_url].to_s
    return default unless raw.start_with?("/") && !raw.start_with?("//")

    uri = URI.parse(raw)
    uri.scheme.present? || uri.host.present? ? default : uri.to_s
  rescue URI::InvalidURIError
    default
  end

  # Retour après l'édition (Michael, 2026-10-18) : on revient TOUJOURS à la vue
  # d'où le formulaire a été ouvert (agenda, liste des séjours, paiements, fiche
  # client…). Le chemin vient du `return_to` du lien — la modale séjour l'ajoute
  # avec `open_stay` pour se rouvrir au retour, cf. stay_details_controller.js —
  # sinon du Referer. Même garde que `merge_redirect_url` : chemin interne
  # seulement (pas d'open-redirect). Le formulaire lui-même est écarté (sinon on
  # y reviendrait en boucle), et `modal` est retiré : le fragment de modale n'est
  # pas une page. `drop` retire d'autres paramètres (cf. `destroy`).
  def stay_return_path(raw, drop: [])
    raw = raw.to_s
    return if raw.blank? || raw.include?("\\")

    uri = URI.parse(raw)
    return if uri.host.present? && uri.host != request.host
    return if uri.scheme.present? && uri.host.blank?

    path = uri.path.to_s
    return unless path.start_with?("/") && !path.start_with?("//")
    return if path.match?(%r{\A/(stays|bookings|space_bookings)/(new|\d+/edit)/?\z})

    query = Rack::Utils.parse_nested_query(uri.query).except("modal", *drop)
    query.empty? ? path : "#{path}?#{query.to_query}"
  rescue URI::InvalidURIError
    nil
  end

  def merge_success_message(target, sources)
    ids = sources.map { |s| "##{s.id}" }.join(" et ")
    total = helpers.humanized_money_with_symbol(target.total_amount)
    balance = helpers.humanized_money_with_symbol(Money.new(target.amount_due_cents))
    "Séjour#{'s' if sources.size > 1} #{ids} fusionné#{'s' if sources.size > 1} dans ##{target.id} — total recalculé : #{total}, solde : #{balance}."
  end

  def set_home_view
    @home_view = true
  end

  def set_stay
    @stay = Stay.find(params[:id])
  end

  # Applique la note interne (`internal_notes`, ActionText depuis l'issue #313) et
  # la note publique (`public_notes`, ActionText) saisies au form. `merge_auto`
  # distingue les deux canaux : à la CRÉATION, on concatène la note interne saisie
  # avec l'éventuelle note auto déjà posée par le Builder (multi-chiens) ; à
  # l'ÉDITION, on écrase.
  #
  # Les deux notes sont désormais du HTML : la concaténation colle deux fragments
  # bout à bout au lieu de joindre par `\n\n`, et la vacuité se teste sur le TEXTE
  # (un éditeur vidé renvoie `<div><br></div>`, qui n'est pas une chaîne vide).
  def apply_admin_notes(stay, merge_auto:)
    return if stay.nil?

    submitted = stay_params[:internal_notes].to_s
    admin_internal = Stays::InternalNote.present?(submitted) ? submitted : nil

    stay.internal_notes =
      if merge_auto
        auto = Stays::InternalNote.html_for(stay).presence
        auto = nil if auto && admin_internal &&
                      Stays::InternalNote.plain_text(auto) == Stays::InternalNote.plain_text(admin_internal)
        [admin_internal, auto].compact.join.presence
      else
        admin_internal
      end

    stay.public_notes = stay_params[:public_notes] if stay_params.key?(:public_notes)
    stay.save!
  end

  # Demande de facture posée depuis le formulaire séjour (Michael 2026-09-02).
  # Appliquée APRÈS la création / mise à jour, comme les notes : le Builder et
  # l'AdminUpdater ne connaissent que la composition, pas la facturation.
  #
  # Le champ est un `<select>` à trois valeurs. Une valeur forgée est IGNORÉE
  # (on ne touche pas au statut existant) plutôt que refusée : ce champ ne doit
  # jamais faire échouer l'enregistrement d'un séjour.
  def apply_invoice_status(stay)
    return if stay.nil?
    return unless stay_params.key?(:invoice_status)

    submitted = stay_params[:invoice_status].to_s
    return unless submitted.blank? || Stay::INVOICE_STATUSES.key?(submitted)

    stay.update!(invoice_status: submitted.presence)
  end

  # Refusé : la saisie est restée à l'écran, il n'y manque que l'erreur. Le nom
  # manquant d'une organisation se dit sur son champ.
  def refuse_form(fallback, message)
    field = @draft.organization_name_missing? ? :organization_name : :base
    redirect_back_or_to fallback, inertia: { errors: { field => message } }
  end

  def form_props = Stays::FormProps.new(stay: @stay, draft: @draft, user: current_user, view: helpers)

  # Concatène l'avertissement de disponibilité (force-dispo) et celui des espaces
  # non enregistrables (issue #75), pour un flash unique. nil si aucun des deux.
  # Avertissements de cuisine (epic #219, phase 2) : plafond de convives dépassé,
  # délai trop court. Ils s'affichent APRÈS la sauvegarde, en jaune : la saisie
  # reste toujours acceptée.
  def kitchen_warnings(stay)
    return nil if stay.nil?

    stay.meal_orders.active.chronological.flat_map { |line| line.warnings.map { |w| "#{kitchen_line_prefix(line)} : #{w}." } }.join(" ").presence
  end

  def kitchen_line_prefix(line)
    return line.label if line.date.blank?

    "#{line.label} du #{I18n.l(line.date, format: :long)}"
  end

  def combined_warning(service)
    [service.availability_warning, service.space_warning].compact.join(" ").presence
  end

  # Construit un `Reservations::Draft` (contrat commun Builder/PricingModel)
  # depuis les paramètres du formulaire admin.
  def build_draft
    p = stay_params
    contact = customer_contact(p)
    Reservations::Draft.new(
      # Le <select> gîte (mode chambres) OU, à défaut, le 1er gîte sélectionné dans
      # la grille nuit par nuit (mode gîte entier). Le Builder/AdminUpdater posent
      # UN Booking par gîte : comme le funnel, un séjour multi-gîtes se ramène au
      # 1er gîte choisi (limitation assumée du modèle mono-Booking, issue #138).
      lodging_id:     p[:lodging_id].presence || Array(p[:lodging_night_ids]).map { |v| v.to_s.presence }.compact.first,
      booking_type:   p[:booking_type],
      room_ids:       room_ids_param(p),
      # Grille hébergement nuit par nuit (parité funnel) : le gîte occupé nuit par
      # nuit. Le Draft dérive `lodging` de la 1re nuit ; DraftReconstructor le
      # reconstruit depuis les Booking. Absent (mode chambres / select) → nil.
      lodging_night_ids: p[:lodging_night_ids],
      arrival_date:   p[:arrival_date],
      departure_date: p[:departure_date],
      arrival_time:   p[:arrival_time],
      departure_time: p[:departure_time],
      adults:         p[:adults],
      children:       p[:children],
      dogs_count:     p[:dogs_count],
      group_name:     p[:group_name],
      # Catégorie de séjour (Michael 2026-07-21) : le `<select>` du form admin
      # circule par le Draft, comme `group_name`, jusqu'au Stay (Builder/Updater).
      category:       p[:category],
      customer_id:    contact[:customer_id],
      first_name:     contact[:first_name],
      last_name:      contact[:last_name],
      email:          contact[:email],
      phone:          contact[:phone],
      customer_type:     contact[:customer_type],
      organization_name: contact[:organization_name],
      experiences:    activity_entries(p),
      halls:          space_entries(p),
      # Dehors, nuit par nuit : le Draft en dérive `campings`/`vans`/`hamacs`,
      # par le même chemin que la réservation en ligne.
      per_night_resources: p[:per_night_resources],
      meals:          meal_entries(p),
      # Draps (epic #260, phase 2) : deux compteurs du bloc « Options », parité
      # funnel — mêmes clés, même devis, même persistance.
      linen_single:   p[:linen_single],
      linen_double:   p[:linen_double],
      linen_included: p[:linen_included],
      extra_lodging_id: p[:extra_lodging_id],
      # Terrasse (ADMIN uniquement, décision Michael 2026-07-20) : lignes datées
      # {date, people}. Le funnel public ne porte JAMAIS cette clé (non permise
      # dans le contrôleur public) ; ce contrôleur admin la lit du form.
      terrasses:      terrace_entries(p),
      # Espaces date-par-date (issue parité funnel) : grille nuits × espaces,
      # MÊME représentation que le funnel public (`space_slots[kind][night_idx]`).
      # Le concern SpaceComposition la fusionne avec `halls` (mutuellement
      # exclusifs ici : le form rend la grille OU les lignes, jamais les deux).
      space_slots:    p[:space_slots],
      # Précision libre du besoin d'espace (textarea de la grille espaces, parité
      # funnel) : rangée à la création dans la note interne préfixée du
      # SpaceBooking (SpaceComposition), visible dans la modale admin.
      spaces_note:    p[:spaces_note]
    )
  end

  # Chambres cochées (mode chambres seules, epic #81, Phase 5). Tableau de la
  # forme stay[room_ids][] ; on ne garde que des entiers exploitables.
  def room_ids_param(p)
    Array(p[:room_ids]).map { |id| id.to_i }.reject(&:zero?)
  end

  def parse_form_date(value)
    return nil if value.blank?
    Date.parse(value.to_s)
  rescue ArgumentError, TypeError
    nil
  end

  # Lignes de cuisine {id, kind, date, moment, people, notes} — on écarte les
  # lignes incomplètes. L'`id` (champ caché du form) permet la réconciliation en
  # place : sans lui, éditer un séjour effacerait la validation de la cuisine.
  def meal_entries(p)
    rows = p[:meals]
    rows = rows.respond_to?(:values) ? rows.values : Array(rows)
    rows.filter_map do |row|
      kind   = row[:kind].to_s
      people = row[:people].to_i
      next if kind.blank? || people < 1
      { id:     row[:id].presence,
        kind:   kind,
        date:   row[:date].to_s.presence,
        moment: row[:moment].to_s.presence,
        people: people,
        notes:  row[:notes].to_s.presence }
    end
  end

  # Terrasse datée {date, people} — une ligne par JOUR d'occupation. On écarte les
  # lignes incomplètes (sans date ou sans personnes). ADMIN uniquement.
  def terrace_entries(p)
    rows = p[:terrasses]
    rows = rows.respond_to?(:values) ? rows.values : Array(rows)
    rows.filter_map do |row|
      date   = row[:date].to_s.presence
      people = row[:people].to_i
      next if date.blank? || people < 1
      { date: date, people: people }
    end
  end

  # Coordonnées client : soit un client existant sélectionné — on transmet alors
  # son `customer_id`, seule identité fiable depuis qu'un client peut vivre sans
  # email (issue #232) — soit un nouveau client saisi à la volée, sans
  # `customer_id` pour que Builder/Updater créent bien une fiche neuve.
  def customer_contact(p)
    if p[:customer_mode].to_s == "new"
      nc = p[:new_customer] || {}
      { first_name: nc[:first_name], last_name: nc[:last_name], email: nc[:email], phone: nc[:phone],
        customer_type: nc[:customer_type], organization_name: nc[:organization_name] }
    elsif (customer = Customer.find_by(id: p[:customer_id]))
      { customer_id: customer.id,
        first_name: customer.first_name, last_name: customer.last_name, email: customer.email, phone: customer.phone,
        customer_type: customer.customer_type, organization_name: customer.organization_name }
    else
      {}
    end
  end

  # Entrées d'activités : une ligne déjà enregistrée porte son créneau
  # (`availability_id`), une nouvelle l'activité, le jour et l'heure convenus
  # (Michael, 2026-12-30). On borne au périmètre de l'utilisateur. Un jour ou une
  # heure qui manque n'écarte pas la ligne : l'enregistrement le dit.
  def activity_entries(p)
    rows = p[:experiences]
    rows = rows.respond_to?(:values) ? rows.values : Array(rows)
    slots = ExperienceAvailability.for_user(current_user).where(id: rows.pluck(:availability_id)).index_by(&:id)
    experiences = Experience.for_user(current_user).where(id: rows.pluck(:experience_id)).ids

    rows.filter_map do |row|
      participants = row[:participants].to_i
      next if participants < 1

      entry = { participants: participants, status: row[:status].presence_in(ExperienceBooking::ADMIN_CREATABLE_STATUSES) }
      if row[:availability_id].present?
        slot = slots[row[:availability_id].to_i]
        entry.merge(id: slot.experience_id, availability_id: slot.id) if slot
      elsif experiences.include?(row[:experience_id].to_i)
        entry.merge(id: row[:experience_id].to_i, date: row[:date].to_s, starts_at: row[:starts_at].to_s)
      end
    end
  end

  # Entrées d'espaces (epic #66, Phase 2) : chaque ligne du form porte un espace
  # (`kind` = clé de pricing grande_salle/petite_salle/cuisine_pro), une `date` et
  # une `period` (journee/soiree/journee_et_soiree). On écarte les lignes
  # incomplètes ; le résultat alimente `Reservations::Draft#halls` — commun au
  # devis (PricingModel) ET à la persistance (SpaceComposition).
  def space_entries(p)
    rows = p[:halls]
    rows = rows.respond_to?(:values) ? rows.values : Array(rows)
    rows.filter_map do |row|
      kind   = row[:kind].to_s
      date   = row[:date].to_s
      period = row[:period].to_s
      next if kind.blank? || date.blank? || period.blank?
      { kind: kind, date: date, period: period }
    end
  end

  def requested_status
    stay_params[:status]
  end

  # Email « votre séjour est confirmé » (Malau, 2026-08-20). Tous les garde-fous
  # vivent dans `Stays::ConfirmationNotifier` — idempotence par
  # `confirmation_email_sent_at`, silence sur un client fourre-tout, sur un
  # séjour sans email et sur un séjour déjà terminé. On l'appelle donc sans
  # condition autre que « le séjour est confirmé » ; le service tranche.
  def notify_confirmation(stay)
    return if stay.blank?

    Stays::ConfirmationNotifier.call(stay)
  end

  # Canal d'attribution du séjour (epic #81, Phase 3). Validé contre `SOURCES`
  # (le service borne / préserve ensuite). nil si absent ou forgé — l'appelant
  # décide du repli (create → "manual" ; update → source d'origine préservée).
  def requested_source
    src = stay_params[:source]
    Stay::SOURCES.include?(src) ? src : nil
  end

  # Attribution OTA à propager au Booking d'occupation (Airbnb/Booking.com/web).
  def requested_platform
    stay_params[:platform].presence
  end

  # Prix imposé (€ saisis) → cents. Vide = nil (pas d'override → devis B2C).
  # Tolère la virgule décimale (locale FR) et un éventuel symbole/espaces.
  def requested_price_override_cents
    raw = stay_params[:price_override].to_s.strip
    return nil if raw.blank?
    normalized = raw.tr(",", ".").delete("^0-9.-")
    return nil if normalized.blank?
    cents = (BigDecimal(normalized) * 100).round
    # Négatif = saisie invalide, jamais un prix (le `min: 0` du champ n'est
    # qu'un garde-fou client). 0 € reste un override valide.
    cents.negative? ? nil : cents
  rescue ArgumentError
    nil
  end

  def force_availability?
    ActiveModel::Type::Boolean.new.cast(stay_params[:force_availability])
  end

  # Paiement initial en attente (création, refonte 2026-07-22) : case cochée.
  def create_initial_payment?
    ActiveModel::Type::Boolean.new.cast(stay_params[:create_initial_payment])
  end

  # Montant (€ saisis) du paiement initial → cents. Vide/invalide = nil (le Builder
  # retombe alors sur l'acompte du devis). Même normalisation FR que le prix imposé.
  def initial_payment_amount_cents
    raw = stay_params[:initial_payment_amount].to_s.strip
    return nil if raw.blank?
    normalized = raw.tr(",", ".").delete("^0-9.-")
    return nil if normalized.blank?
    cents = (BigDecimal(normalized) * 100).round
    cents.positive? ? cents : nil
  rescue ArgumentError
    nil
  end

  # Montant de l'acompte saisi à la pré-confirmation (€) → cents. Même
  # normalisation FR que `#initial_payment_amount_cents` (virgule décimale).
  # Une saisie vide ou illisible donne 0 : c'est `Stays::PreConfirmer` qui
  # refuse et rend le message — le contrôleur ne double pas la validation.
  def pre_confirmation_amount_cents
    raw = params[:deposit_amount].to_s.strip
    return 0 if raw.blank?
    normalized = raw.tr(",", ".").delete("^0-9.-")
    return 0 if normalized.blank?
    (BigDecimal(normalized) * 100).round
  rescue ArgumentError
    0
  end

  def stay_params
    params.fetch(:stay, {})
  end
end
