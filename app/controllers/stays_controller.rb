class StaysController < BaseController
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
    # statut, le solde ou l'apporteur filtrés (Michael, 2026-10-19) : on sait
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
    @quarter_counts = quarter_counts_for(@quarter.year)

    @amounts = Stays::IndexAmounts.new(@stays).call
    @stays   = @stays.select { |stay| @filter.keep?(stay, @amounts[stay.id]) } if @filter.balance_due? && !@stay_id_match
    # Commissions de l'apporteur filtré (Michael, 2026-10-18) : total de ce qui
    # est DÛ sur la liste affichée, et combien de séjours n'y sont pas encore.
    # Lecture seule — rien n'est versé ni émis d'ici.
    if @filter.referral && !@stay_id_match
      commissions = @stays.map { |stay| Stays::ReferralCommission.new(stay, paid_cents: @amounts[stay.id]&.paid_cents.to_i) }
      due = commissions.select(&:due?)
      @referral_summary = {
        label:         Stay::REFERRALS.dig(@filter.referral, :label),
        rate_label:    commissions.first&.rate_label || Stays::ReferralCommission.new(Stay.new(referral: @filter.referral)).rate_label,
        due_cents:     due.sum(&:amount_cents),
        due_count:     due.size,
        pending_count: commissions.size - due.size
      }
    end
    @stays   = StayDecorator.decorate_collection(@stays)
  end

  # Deux rendus : `?modal=1` (fetch du contrôleur Stimulus stay-details) →
  # fragment sans layout injecté dans la modale [tranche 1] ; navigation
  # directe → fiche séjour pleine page (cible du « Annuler » de l'édition et
  # des liens de la table /stays).
  def show
    @stay = Stay.includes(stay_items: :bookable, customer: []).find(params[:id]).decorate
    @assignable_availabilities = assignable_availabilities_for(@stay)
    render layout: false if params[:modal].present?
  end

  # Vue admin Pôle Accueil — Stays récents filtrables par canal d'attribution
  # (source), pour observer la transition Tally → /reservation (AC-T2-23/24).
  # Protégée Devise via BaseController (préserve ISC-3).
  def recent
    @source = params[:source].presence
    @sources = Stay::SOURCES
    @stays = Stay.from_source(@source).recent.includes(:customer).limit(100).decorate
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
    @preselected_customer_id ||= Customer.where(id: params[:customer_id]).pick(:id) if params[:customer_id].present?
    prepare_form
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
      redirect_to recent_stays_path
    else
      @stay  = Stay.new(status: requested_status.presence || "pending")
      @quote = safe_quote(@draft)
      flash.now[:alert] = builder.error_message(default: "Le séjour n'a pas pu être créé.")
      keep_submitted_form
      prepare_form
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @draft = Stays::DraftReconstructor.new(@stay).to_draft
    @return_to = stay_return_path(params[:return_to]) || stay_return_path(request.referer)
    prepare_form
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
    @return_to = stay_return_path(params[:return_to])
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
      notify_confirmation(@stay) unless was_confirmed
      flash[:notice] = "Séjour mis à jour."
      flash[:alert]  = combined_warning(updater)
      flash[:info]   = kitchen_warnings(@stay)
      redirect_to @return_to || recent_stays_path
    else
      @quote = safe_quote(@draft)
      flash.now[:alert] = updater.error_message(default: "Le séjour n'a pas pu être mis à jour.")
      keep_submitted_form
      prepare_form
      render :edit, status: :unprocessable_entity
    end
  end

  # Grilles de composition datées (hébergement + espaces + camping/van/hamacs) —
  # rechargées quand les dates changent dans le form (bug 2026-07-20 : les
  # grilles restaient figées sur les dates de chargement, on ne pouvait composer
  # que la 1re nuit sur un séjour rallongé).
  #
  # Le form POSTe sa composition COMPLÈTE (mêmes params que `#quote`) et on
  # rebâtit le Draft avec `build_draft` : le frame se re-rend sur les NOUVELLES
  # colonnes SANS perdre la saisie (Michael 2026-07-27). Avant, le Draft ne
  # portait que les deux dates — changer une date après avoir composé vidait
  # tout ce qui vit dans le frame : tentes, vans, hamacs, nuits de gîte, grille
  # espaces et note « précision du besoin ».
  #
  # Les valeurs de grille sont conservées PAR INDEX DE NUIT (nuit 1 reste nuit 1),
  # ce qui préserve la composition quand on décale ou rallonge le séjour ; les
  # nuits ajoutées arrivent à zéro et celles retirées tombent (le Draft borne les
  # grilles à la fenêtre, cf. `Reservations::Draft#night_values`).
  #
  # Repli GET dates-seules conservé : sans JS (ou si le frame est navigué
  # directement), on retombe sur l'ancien comportement.
  def compose_grids
    @draft = if params[:stay].present?
               build_draft
             else
               Reservations::Draft.new(
                 arrival_date:   params[:arrival_date],
                 departure_date: params[:departure_date]
               )
             end
    @stay_nights = stay_nights_for_grid
    @stay_days   = stay_days_for_spaces
    # La grille hébergement fait partie du frame rechargé : il lui faut les gîtes
    # et leur dispo aux nouvelles dates (l'exclusion du séjour édité passe par
    # `exclude_stay_id`, transmis par le controller stay-grids en édition).
    @lodgings = bookable_lodgings
    @stay = Stay.find_by(id: params[:exclude_stay_id]) if params[:exclude_stay_id].present?
    @lodging_availability = stay_lodging_availability(@lodgings, @stay_nights)
    # Les activités font partie du frame : leur liste dépend des dates, elle doit
    # donc être recalculée ici, sinon changer les dates rechargerait les grilles
    # en laissant des créneaux hors fenêtre à l'écran.
    @assignable_availabilities = form_assignable_availabilities(@draft)

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("stay_compose_grids", partial: "stays/compose_grids")
      end
      format.html { render layout: false }
    end
  end

  # Disponibilité de l'hébergement en temps réel (issue #77). Réutilise
  # `Lodging#available_between?` (source unique de vérité, veto Grand-Duc /
  # chambres partagées inclus). Répond en JSON, INFORME sans bloquer : le form
  # garde la checkbox « Forcer la disponibilité » comme seule décision de blocage.
  #   - `checkable: false` tant que l'hébergement ou les dates manquent ;
  #   - `available: true/false` sinon.
  def availability
    lodging = Lodging.find_by(id: params[:lodging_id])
    from    = parse_form_date(params[:arrival_date])
    to      = parse_form_date(params[:departure_date])

    if lodging.nil? || from.nil? || to.nil? || to < from
      return render json: { checkable: false }
    end

    # Exclusion du séjour ÉDITÉ (bug callout d'indispo à tort) : en édition, la
    # dispo du form comptait les Reservation DU SÉJOUR LUI-MÊME → callout
    # « indisponible » injustifié. On exclut ici ses propres Booking, comme
    # `Stays::AdminUpdater#lodging_available?` le fait au submit.
    exclude_ids = own_booking_ids(params[:exclude_stay_id])

    # Mode chambres seules (epic #81, Phase 5) : la dispo porte sur les chambres
    # cochées, pas sur tout le gîte. Sans chambre cochée, rien à vérifier.
    if params[:booking_type].to_s == "rooms"
      room_ids = Array(params[:room_ids]).reject(&:blank?)
      return render json: { checkable: false } if room_ids.empty?
      return render json: {
        checkable: true,
        available: form_availability(lodging, room_ids: room_ids, from: from, to: to, exclude_booking_ids: exclude_ids),
        lodging:   lodging.name
      }
    end

    render json: {
      checkable: true,
      available: form_availability(lodging, room_ids: nil, from: from, to: to, exclude_booking_ids: exclude_ids),
      lodging:   lodging.name
    }
  end

  # Booking ids d'occupation d'un séjour (à exclure de la dispo en édition). []
  # si pas de séjour (création) — la dispo garde alors son comportement historique.
  def own_booking_ids(stay_id)
    return [] if stay_id.blank?
    stay = Stay.find_by(id: stay_id)
    return [] if stay.nil?
    stay.stay_items.where(bookable_type: "Booking").pluck(:bookable_id)
  end

  # Dispo affichée par le form. SANS exclusion (création) → méthodes modèle
  # (source unique, comportement inchangé). AVEC exclusion (édition) → mêmes
  # règles de dates (issue #94) en ignorant les Reservation confirmées des Booking
  # du séjour édité — miroir EXACT de `Stays::AdminUpdater#lodging_available?`.
  def form_availability(lodging, room_ids:, from:, to:, exclude_booking_ids:)
    rooms_mode = room_ids.present?
    if exclude_booking_ids.blank?
      return rooms_mode ? lodging.rooms_available_between?(room_ids, from, to) : lodging.available_between?(from, to)
    end

    if rooms_mode
      ids = lodging.rooms.where(id: room_ids).pluck(:id)
      return false if ids.empty?
    else
      ids = lodging.rooms.pluck(:id)
      return lodging.unavailabilities.where(date: from..to).none? if ids.empty?
    end

    last_night = [to - 1, from].max
    # Statuts bloquants (Michael 2026-09-08) : `Stay::BLOCKING_STATUSES`, la même
    # source que les méthodes modèle empruntées par la branche sans exclusion.
    scope = Reservation.joins(:booking)
                       .where(date: from..last_night, room_id: ids, bookings: { status: Stay::BLOCKING_STATUSES })
                       .where.not(bookings: { id: exclude_booking_ids })
    scope.none? && lodging.unavailabilities.where(date: from..to).none?
  end

  # Devis live du form de composition (issue #73). Reconstruit le `Draft` depuis
  # les params du form (même helper que create/update) et recalcule le panneau
  # « Devis (B2C) » via `PricingModel` — MÊME barème que le submit, aucun nouveau
  # calcul. Réponse Turbo Stream qui remplace le panneau sur place.
  def quote
    @draft = build_draft
    @quote = safe_quote(@draft)

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("stay-quote-panel", partial: "stays/quote_panel")
      end
    end
  end

  # Action rapide depuis la modale du calendrier (issue #76) : bascule pending ↔
  # confirmed sans ouvrir le form d'édition. Propage le statut aux réservables
  # pour garder le veto de dispo cohérent (cf. `Stays::QuickStatusUpdater`).
  # Réponse Turbo Stream : rafraîchit le contenu de la modale sur place.
  def update_status
    # `notify_customer` n'arrive que de la modale « séjour passé » ; absent, le
    # notifier garde la main (cf. `Stays::QuickStatusUpdater`).
    notify = params.key?(:notify_customer) ? ActiveModel::Type::Boolean.new.cast(params[:notify_customer]) : nil
    updater = Stays::QuickStatusUpdater.new(stay: @stay, status: params[:status], notify_customer: notify)
    ok = updater.run
    @stay = Stay.includes(stay_items: :bookable, customer: []).find(@stay.id).decorate
    @assignable_availabilities = assignable_availabilities_for(@stay)

    respond_to do |format|
      format.turbo_stream do
        flash.now[:alert] = updater.error_message unless ok
        render turbo_stream: turbo_stream.replace("stay-details-#{@stay.id}", partial: "stays/details")
      end
      format.html { redirect_to recent_stays_path, notice: (ok ? "Statut mis à jour." : updater.error_message) }
    end
  end

  # Renvoi MANUEL de l'email « votre séjour est confirmé » (Malau, 2026-08-20).
  # Le filet quand le client dit « je n'ai rien reçu » ou a changé d'adresse :
  # `force: true` passe outre `confirmation_email_sent_at` ET la borne « séjour
  # déjà terminé ». Les garde-fous qui restent sont ceux qui protègent d'un
  # envoi ABSURDE : séjour non confirmé, sans email, ou rattaché à un
  # fourre-tout. Même réponse Turbo Stream que `#update_status` — la modale se
  # rafraîchit sur place, et l'horodatage d'envoi s'y met à jour.
  def send_confirmation_email
    notifier = Stays::ConfirmationNotifier.new(stay: @stay, force: true)
    sent = notifier.run
    message = sent ? "Email de confirmation envoyé à #{@stay.customer.email}." : notifier.skip_reason

    @stay = Stay.includes(stay_items: :bookable, customer: []).find(@stay.id).decorate
    @assignable_availabilities = assignable_availabilities_for(@stay)

    respond_to do |format|
      format.turbo_stream do
        sent ? flash.now[:notice] = message : flash.now[:alert] = message
        render turbo_stream: turbo_stream.replace("stay-details-#{@stay.id}", partial: "stays/details")
      end
      format.html do
        # `stay_path` rend un fragment de modale sans layout : le repli sans JS
        # retourne à l'index des séjours, comme `#update_status`.
        redirect_to recent_stays_path, (sent ? { notice: message } : { alert: message })
      end
    end
  end

  # --- Pré-confirmation par le Pôle Accueil (issue #215) --------------------
  # L'acompte n'est plus demandé à la soumission du funnel : il l'est ICI, après
  # qu'un humain a regardé la demande. L'action est donc en DEUX temps — un écran
  # qui montre le total et propose un montant, puis l'envoi. Le montant est
  # ajustable : 50 % n'est qu'un préremplissage, l'équipe décide.

  def pre_confirm
    @suggested_amount_cents = Stays::PreConfirmer.suggested_amount_cents(@stay)
    @deposit_amount = format_amount_field(@suggested_amount_cents)
  end

  def create_pre_confirmation
    service = Stays::PreConfirmer.new(stay: @stay, amount_cents: pre_confirmation_amount_cents)

    if service.run
      message = "Séjour pré-confirmé. Demande d'acompte envoyée à #{@stay.customer.email}."
      # L'email peut avoir échoué SANS annuler la pré-confirmation (envoi hors
      # transaction) : on le dit plutôt que de laisser croire à un envoi réussi.
      redirect_to stay_path(@stay), (service.email_error ? { alert: service.email_error } : { notice: message })
    else
      @suggested_amount_cents = Stays::PreConfirmer.suggested_amount_cents(@stay)
      @deposit_amount = params[:deposit_amount]
      flash.now[:alert] = service.error_message
      render :pre_confirm, status: :unprocessable_entity
    end
  end

  # --- Refus d'une demande par le Pôle Accueil (Michael 2026-09-08) ---------
  # Le pendant du « oui » ci-dessus. Deux temps, comme la pré-confirmation : un
  # écran qui rappelle le séjour et exige un MOTIF, puis son application.
  # « Annuler le séjour » n'écrit rien au client ; refuser, si — c'est toute la
  # différence entre les deux boutons.

  def refuse
    @refusal_reason = params[:refusal_reason]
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
                    alert: "Demande refusée. AUCUN email n'a pu être envoyé (client sans adresse ou fourre-tout) — prévenez-le autrement."
      end
    else
      @refusal_reason = params[:refusal_reason]
      flash.now[:alert] = service.error_message
      render :refuse, status: :unprocessable_entity
    end
  end

  # Changement rapide de catégorie depuis la modale séjour (Michael 2026-07-21),
  # sans ouvrir le form d'édition. Le `<select>` + bouton vivent dans un
  # turbo-frame de la modale ; on redirige vers `stay_path` et Turbo remplace le
  # fragment en place (même pattern que les paiements). Une valeur vide retire la
  # catégorie ; une valeur hors liste est refusée par la validation du modèle.
  #
  # DEUX APPELANTS, deux réponses (discriminées par `from`) :
  #   - modale séjour (défaut) : redirection vers `stay_path`, Turbo remplace le
  #     fragment de la modale — comportement historique, inchangé ;
  #   - index Séjours (`from=index`, dropdown en ligne) : Turbo Stream qui
  #     remplace la SEULE cellule concernée. On ne recharge pas les 30 lignes de
  #     la page pour un changement de catégorie.
  def update_category
    category = params.dig(:stay, :category).presence
    ok = @stay.update(category: category)
    error = @stay.errors.full_messages.to_sentence.presence || "Catégorie invalide."

    return update_category_from_index(ok, error) if params[:from] == "index"

    if ok
      redirect_to stay_path(@stay), notice: "Catégorie mise à jour."
    else
      redirect_to stay_path(@stay), alert: error
    end
  end

  # Statut de facturation changé depuis la section « Comptabilité » de la modale
  # (Michael, 2026-10-19). Mêmes valeurs que le formulaire d'édition : vide =
  # « Non requise », qui arrive aussi en `none` (la liste cherchable de la modale
  # ne montre pas d'option vide). Réponse Turbo Stream qui remplace toute la
  # modale, pour que le badge de facture de l'en-tête suive le choix.
  def update_invoice_status
    submitted = params.dig(:stay, :invoice_status).to_s
    submitted = "" if submitted == "none"
    ok = submitted.blank? || Stay::INVOICE_STATUSES.key?(submitted)
    ok &&= @stay.update(invoice_status: submitted.presence)

    @stay = Stay.includes(stay_items: :bookable, customer: []).find(@stay.id).decorate
    @assignable_availabilities = assignable_availabilities_for(@stay)

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("stay-details-#{@stay.id}", partial: "stays/details")
      end
      format.html do
        redirect_to stay_path(@stay), (ok ? { notice: "Statut de facturation mis à jour." } : { alert: "Statut de facturation invalide." })
      end
    end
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
    redirect_to stay_path(@stay), notice: "Note enregistrée."
  end

  # Note POUR LE CLIENT, affichée sur sa page web (Michael, 2026-12-22) : même
  # mécanique, sa propre frame. N'écrit QUE `public_notes`, n'envoie rien.
  def update_public_notes
    submitted = params.dig(:stay, :public_notes).to_s
    @stay.update(public_notes: Stays::InternalNote.present?(submitted) ? submitted : nil)
    redirect_to stay_path(@stay), notice: "Note pour le client enregistrée."
  end

  # Note COMPTABLE de la section « Comptabilité » de la modale (Michael,
  # 2026-10-19) : même mécanique que la note interne, frame comprise. N'écrit
  # QUE `accounting_notes`.
  def update_accounting_notes
    submitted = params.dig(:stay, :accounting_notes).to_s
    @stay.update(accounting_notes: Stays::InternalNote.present?(submitted) ? submitted : nil)
    redirect_to stay_path(@stay), notice: "Note comptable enregistrée."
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
    redirect_to back || recent_stays_path, notice: "Séjour supprimé."
  end

  # --- Fusion de séjours depuis le calendrier (epic #81, Phase 2) -----------
  # Trois fragments SERVEUR successifs. Aucune vérité n'est recalculée en JS :
  # l'étape A (désignation) comme l'étape B (aperçu) sortent d'ici.

  # Étape A — cartes radio de désignation du survivant, avec présélection
  # intelligente motivée. Reçoit `stay_ids[]` (+ éventuel `target_id` pour
  # re-cocher la cible au retour depuis l'aperçu).
  def merge_setup
    @stays = load_merge_stays
    return render_merge_guard if @stays.size < 2

    preselected = @stays.find { |s| s.id == params[:target_id].to_i }
    suggested, reason = helpers.suggested_merge_target(@stays)
    @target = preselected || suggested
    @suggested_id = suggested&.id
    @suggested_reason = reason

    render partial: "stays/merge_setup",
           layout: false,
           formats: [:html],
           locals: { stays: @stays, target: @target, suggested_id: @suggested_id, suggested_reason: @suggested_reason }
  end

  # Étape B — aperçu dry-run (Stays::MergePreview). Reçoit `target_id` + `stay_ids[]`.
  def merge_preview
    stays = load_merge_stays
    return render_merge_guard if stays.size < 2

    target = resolve_merge_target(stays)
    return render_merge_guard(message: "Le séjour survivant ne fait pas partie de la sélection.") if target.nil?
    sources = stays.reject { |s| s.id == target.id }

    preview = Stays::MergePreview.new(target: target, sources: sources).call
    render partial: "stays/merge_preview", layout: false, formats: [:html], locals: { preview: preview, error: nil }
  end

  # Commit — Stays::MergeService, puis redirection calendrier (mois du début du
  # survivant) + flash détaillé. En cas d'échec, re-rendu du fragment d'aperçu
  # avec l'erreur DANS le dialog (422). Appelé en fetch JSON par le contrôleur
  # Stimulus (le flash persiste jusqu'au GET de redirection qui l'affiche).
  def merge
    stays = load_merge_stays
    return render_merge_guard if stays.size < 2

    target = resolve_merge_target(stays)
    return render_merge_guard(message: "Le séjour survivant ne fait pas partie de la sélection.") if target.nil?
    sources = stays.reject { |s| s.id == target.id }

    service = Stays::MergeService.new(target: target, sources: sources)
    if service.run
      target.reload
      flash[:notice] = merge_success_message(target, sources)
      render json: { redirect: merge_redirect_url(target) }
    else
      preview = Stays::MergePreview.new(target: target, sources: sources).call
      render partial: "stays/merge_preview",
             layout: false,
             formats: [:html],
             status: :unprocessable_entity,
             locals: { preview: preview, error: service.error_message }
    end
  end

  private

  # Créneaux proposables à l'ajout d'activité (epic #55, Phase 6) : bornés au
  # périmètre de l'utilisateur (admin global : tout ; porteur : ses activités)
  # ET aux dates du séjour — proposer un créneau du 7/08 sur un séjour du
  # 18-19/07 n'a aucun sens (retour Michael 2026-07-21). Un séjour sans dates
  # retombe sur tous les créneaux à venir.
  def assignable_availabilities_for(stay)
    ExperienceAvailability.assignable_for(current_user, stay)
  end

  # Créneaux proposables DANS LE FORM. Deux différences avec la version fiche :
  #
  #   1. la fenêtre vient du DRAFT, pas du séjour persisté — l'équipe compose et
  #      change les dates avant d'enregistrer, la liste doit suivre la saisie ;
  #   2. on RAJOUTE toujours les créneaux déjà retenus (participants > 0), même
  #      hors fenêtre ou déjà passés. Sans eux leur `input` ne serait pas rendu,
  #      donc pas soumis, et `AdminUpdater#reconcile_experiences!` annulerait
  #      l'activité EN SILENCE (il annule tout créneau du périmètre absent des
  #      params). Décaler les dates d'un séjour ne doit jamais supprimer une
  #      activité déjà réservée sans que personne ne l'ait demandé.
  def form_assignable_availabilities(draft)
    offered  = assignable_availabilities_between(draft&.arrival_date, draft&.departure_date).to_a
    kept_ids = Array(draft&.experiences)
               .select { |e| e[:participants].to_i.positive? }
               .map { |e| e[:availability_id].to_i }
               .reject(&:zero?) - offered.map(&:id)
    return offered if kept_ids.empty?

    extra = ExperienceAvailability.for_user(current_user).includes(:experience).where(id: kept_ids)
    (offered + extra.to_a).sort_by { |a| [a.available_on, a.starts_at.to_s] }
  end

  def assignable_availabilities_between(from, to)
    ExperienceAvailability.assignable_between(current_user, from, to)
  end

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
    return Date.today.beginning_of_quarter unless year.between?(2000, 2100) && quarter.between?(1, 4)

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
      # Le client du séjour source est PRÉSÉLECTIONNÉ dans le <select> « Client
      # existant » (sinon le prérempli n'atterrissait que dans les champs masqués
      # du panneau « Nouveau client » et une soumission partait sans customer_id).
      @preselected_customer_id = source.customer_id
      # Nouvelle arrivée choisie : toute la composition s'y recale (voir le
      # service). Sans elle, le form s'ouvre sans dates et le contrôleur
      # stay-duplicate rappelle cette page dès qu'une arrivée est saisie.
      @duplicate_source  = source
      @duplicate_service = Stays::DuplicateService.new(stay: source, arrival_date: parse_form_date(params[:arrival_date]))
      return @duplicate_service.call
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
  def render_merge_guard(message: "Sélectionne au moins deux séjours existants à fusionner.")
    render partial: "stays/merge_error",
           layout: false,
           formats: [:html],
           status: :unprocessable_entity,
           locals: { message: message }
  end

  # Destination post-fusion. Par défaut le calendrier au mois du survivant ;
  # si le client a fourni un `return_url` (fiche client), on y retourne. Le
  # `return_url` est STRICTEMENT borné à un chemin same-origin (commence par « / »
  # mais pas « // », ni schéma ni hôte) pour couper tout open-redirect, même si
  # ces actions sont déjà derrière Devise. On y injecte `stay_merge_done=1` pour
  # que la page d'arrivée nettoie sa sélection sessionStorage (comme le calendrier).
  def merge_redirect_url(target)
    default = root_path(date: target.arrival_date&.strftime("%Y-%m-%d"), stay_merge_done: 1)
    raw = params[:return_url].to_s
    return default unless raw.start_with?("/") && !raw.start_with?("//")

    uri = URI.parse(raw)
    return default if uri.scheme.present? || uri.host.present?

    query = Rack::Utils.parse_nested_query(uri.query)
    query["stay_merge_done"] = "1"
    uri.query = query.to_query
    uri.to_s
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

  # Réponse au dropdown de catégorie de l'index : Turbo Stream ciblant la seule
  # cellule `stay-category-<id>`. Le fallback HTML (JS coupé, ou soumission hors
  # Turbo) revient à l'index en préservant filtre + recherche courants, pour ne
  # pas éjecter l'utilisateur de sa liste filtrée.
  def update_category_from_index(ok, error)
    stay = @stay.decorate
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "stay-category-#{stay.id}",
          partial: "stays/category_select",
          locals: { stay: stay, error: (ok ? nil : error) }
        )
      end
      format.html do
        redirect_to stays_path(filter: params[:filter].presence, q: params[:q].presence),
                    notice: (ok ? "Catégorie mise à jour." : nil), alert: (ok ? nil : error)
      end
    end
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

  # Concatène l'avertissement de disponibilité (force-dispo) et celui des espaces
  # non enregistrables (issue #75), pour un flash unique. nil si aucun des deux.
  # Avertissements de cuisine (epic #219, phase 2) : plafond de convives dépassé,
  # délai trop court. Ils s'affichent APRÈS la sauvegarde, en jaune, une ligne
  # par avertissement — la saisie reste toujours acceptée.
  def kitchen_warnings(stay)
    return nil if stay.nil?

    stay.meal_orders.active.chronological.flat_map { |line| line.warnings.map { |w| "#{kitchen_line_prefix(line)} : #{w}." } }.presence
  end

  def kitchen_line_prefix(line)
    return line.label if line.date.blank?

    "#{line.label} du #{I18n.l(line.date, format: :long)}"
  end

  def combined_warning(service)
    [service.availability_warning, service.space_warning].compact.join(" ").presence
  end

  #  RIEN NE SE PERD QUAND L'ENREGISTREMENT ÉCHOUE (Michael 2026-12-14). Le
  #  formulaire re-rendu en 422 se remplit d'abord depuis le Draft, qui ne porte
  #  que ce qu'il sait tarifer : le mode client, le client choisi, le canal, la
  #  plateforme, le statut, la case de forçage, les notes, la facture, le
  #  paiement initial et les lignes de repas / terrasse / espaces encore
  #  incomplètes y étaient perdus — l'équipe revenait sur un formulaire à moitié
  #  vide, et un nouveau client disparaissait derrière « Client existant ».
  #  `@submitted` garde la saisie telle quelle ; `_form` la lit en priorité
  #  (`submitted_value` / `submitted_rows`) sur tout ce que le Draft ne porte pas.
  def keep_submitted_form
    @submitted = stay_params
    # Client existant choisi dans la saisie : il doit rester sélectionné (et
    # présent dans le <select> de repli, réduit aux clients connus du form).
    if stay_params[:customer_mode].to_s != "new" && (chosen = Customer.where(id: stay_params[:customer_id]).pick(:id))
      @preselected_customer_id = chosen
    end
  end

  # Données partagées par les vues new/edit.
  def prepare_form
    @lodgings  = bookable_lodgings
    # Client existant : autocomplete via `customers/search` (issue #74). On ne
    # précharge plus TOUS les clients — seul le client courant (édition) alimente
    # le `<select>` de repli sans-JS. La recherche dynamique fait le reste.
    @customers = Customer.where(id: [@stay&.customer_id, @preselected_customer_id].compact).to_a
    # Bornés aux dates SAISIES (retour Michael 2026-07-27) : proposer un créneau
    # du 7/08 sur un séjour du 18-19/07 n'a aucun sens. Cette liste vit dans le
    # frame `stay_compose_grids`, donc elle se rafraîchit quand les dates bougent.
    @assignable_availabilities = form_assignable_availabilities(@draft)
    # Le statut COURANT est ajouté à la liste s'il n'en fait pas partie (issue
    # #215) : un séjour `pre_confirmed` ne doit pas retomber en `pending` à la
    # simple ouverture-enregistrement du form. Cf. le bloc « Statut » de `_form`.
    @statuses = (Stay::STATUSES_ADMIN_CREATABLE + [@stay&.status]).compact_blank.uniq
    # Nuits du séjour : grilles hébergement / camping / van / hamac.
    @stay_nights = stay_nights_for_grid
    # Jours du séjour, départ INCLUS : grille espaces (epic #234, Phase 1). Vide
    # seulement si le séjour n'a pas de dates → le form retombe alors sur les
    # lignes `halls`, seule saisie possible hors fenêtre.
    @stay_days   = stay_days_for_spaces
    # Dispo par gîte × nuit pour la grille hébergement (parité funnel). En édition,
    # on EXCLUT les propres Booking du séjour (sinon ses nuits s'affichent occupées).
    @lodging_availability = stay_lodging_availability(@lodgings, @stay_nights)
    apply_space_grid_prefill
    @quote  ||= safe_quote(@draft)
  end

  # Préremplissage de la GRILLE espaces (issue parité funnel) : quand le séjour a
  # des dates, on convertit les `halls` reconstruits (édition / duplication datée)
  # en `space_slots` (grille nuits × espaces) et on VIDE `halls` — pour que le
  # devis, la persistance ET le rendu utilisent UNE seule représentation (jamais
  # les deux → pas de double-compte). Idempotent : no-op si la grille n'est pas
  # active, ou si le draft porte déjà des `space_slots` (re-render POST grille).
  def apply_space_grid_prefill
    Stays::SpaceGridPrefill.apply!(@draft, @stay_days)
  end

  # Hébergements tarifables (barème B2C forfaitaire, `Pricing::Catalog`), dans
  # l'ordre du catalogue. Même barème que le funnel public — surtout PAS le
  # barème admin par tier (décision figée epic #66).
  def bookable_lodgings
    names = Pricing::Catalog::LODGING_RATES.keys
    Lodging.where(name: names).sort_by { |l| names.index(l.name) || 99 }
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
      # Grille camping/van par nuit (parité funnel, Michael 2026-07-20) : quand le
      # form poste `stay[per_night_resources][tente|van][]`, le Draft en dérive
      # `campings`/`vans` — même chemin que le funnel public. `campings:`/`vans:`
      # ci-dessous ne servent plus que de REPLI (grille absente : emails legacy /
      # form historique reconstruit sans dates).
      per_night_resources: p[:per_night_resources],
      campings:       camping_entries(p),
      vans:           van_entries(p),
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

  # Nuits-colonnes des grilles à la NUIT (hébergement, camping, van, hamac) :
  # [arrivée, départ), départ exclu — on ne dort pas la nuit du départ.
  def stay_nights_for_grid
    arrival   = parse_form_date(@draft&.arrival_date&.to_s)
    departure = parse_form_date(@draft&.departure_date&.to_s)
    return [] if arrival.nil? || departure.nil? || departure <= arrival
    (arrival...departure).to_a
  end

  # Jours-colonnes de la grille ESPACES (epic #234, Phase 1) : [arrivée, départ],
  # départ INCLUS. Une salle se loue à la journée — un groupe qui dort 4 nuits du
  # lundi au vendredi occupe bel et bien la salle le vendredi. Un séjour à la
  # journée (arrivée = départ, 0 nuit) donne donc UNE colonne, là où la grille par
  # nuit n'en donnait aucune et faisait retomber le form sur les lignes `halls`.
  # [] seulement si les dates manquent ou sont incohérentes.
  def stay_days_for_spaces
    arrival   = parse_form_date(@draft&.arrival_date&.to_s)
    departure = parse_form_date(@draft&.departure_date&.to_s)
    return [] if arrival.nil? || departure.nil? || departure < arrival
    (arrival..departure).to_a
  end

  # Dispo `{ lodging_id => [bool par nuit] }` pour la grille hébergement admin.
  # Miroir de `build_stay_availability` du funnel, MAIS on exclut les propres
  # Booking du séjour édité (`@stay`) : sans cela, un séjour confirmé afficherait
  # ses propres nuits comme « occupées » et perdrait sa sélection au rendu.
  def stay_lodging_availability(lodgings, nights)
    return {} if Array(nights).empty?
    start_date  = nights.first
    end_date    = nights.last
    exclude_ids = @stay&.persisted? ? @stay.stay_items.where(bookable_type: "Booking").pluck(:bookable_id) : []
    Array(lodgings).each_with_object({}) do |lodging, result|
      room_ids = lodging.rooms.pluck(:id)
      # Statuts bloquants (Michael 2026-09-08) : parité stricte avec la grille du
      # funnel (`Public::ReservationsController#build_stay_availability`).
      reserved = Reservation.joins(:booking)
                            .where(date: start_date..end_date, room_id: room_ids, bookings: { status: Stay::BLOCKING_STATUSES })
                            .where.not(bookings: { id: exclude_ids })
                            .pluck(:date).to_set
      unavail  = lodging.unavailabilities.where(date: start_date..end_date).pluck(:date).to_set
      occupied = reserved | unavail
      result[lodging.id] = nights.map { |night| !occupied.include?(night) }
    end
  end

  # Chambres cochées (mode chambres seules, epic #81, Phase 5). Tableau de la
  # forme stay[room_ids][] ; on ne garde que des entiers exploitables.
  def room_ids_param(p)
    Array(p[:room_ids]).map { |id| id.to_i }.reject(&:zero?)
  end

  # Nombre de nuits déduit des dates du formulaire (pour tarifer camping/van).
  def nights_from_params(p)
    arrival   = parse_form_date(p[:arrival_date])
    departure = parse_form_date(p[:departure_date])
    return 0 if arrival.nil? || departure.nil?
    (departure - arrival).to_i.clamp(0, 10_000)
  end

  def parse_form_date(value)
    return nil if value.blank?
    Date.parse(value.to_s)
  rescue ArgumentError, TypeError
    nil
  end

  # Camping (epic #66, Phase 3) : le form porte un nombre de personnes ; le
  # camping occupe toute la fenêtre du séjour (nights déduit des dates).
  def camping_entries(p)
    people = p.dig(:camping, :people).to_i
    return [] if people < 1
    nights = nights_from_params(p)
    return [] if nights < 1
    [{ kind: "tente", people: people, nights: nights }]
  end

  # Van / camping-car : le form porte un nombre de véhicules. Une entrée par
  # véhicule (contrat PricingModel : une ligne `:van` par entrée).
  def van_entries(p)
    vehicles = p.dig(:van, :vehicles).to_i
    return [] if vehicles < 1
    nights = nights_from_params(p)
    return [] if nights < 1
    Array.new(vehicles) { { nights: nights } }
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

  # Entrées d'activités : chaque ligne porte un créneau (`availability_id`) et un
  # nombre de participants. On borne au périmètre de l'utilisateur et on résout
  # l'`experience_id` (nécessaire au devis B2C via `PricingModel`).
  def activity_entries(p)
    rows = p[:experiences]
    rows = rows.respond_to?(:values) ? rows.values : Array(rows)
    allowed = ExperienceAvailability.for_user(current_user).index_by(&:id)

    rows.filter_map do |row|
      availability_id = row[:availability_id].to_i
      participants    = row[:participants].to_i
      next if availability_id < 1 || participants < 1
      avail = allowed[availability_id]
      next unless avail
      { id: avail.experience_id, availability_id: availability_id, participants: participants }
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

  # Cents → valeur du `number_field` (€, point décimal). `%g` évite le « 372.50 »
  # traînant sur un montant rond.
  def format_amount_field(cents)
    cents.to_i.positive? ? format("%g", cents / 100.0) : nil
  end

  def safe_quote(draft)
    draft&.quote
  rescue StandardError
    nil
  end

  def stay_params
    params.fetch(:stay, {})
  end

  def set_presenters; end
end
