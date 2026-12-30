# frozen_string_literal: true

module Stays
  # Les données de la fiche d'un séjour en React
  # (app/frontend/components/stays/StaySheet.tsx), pour la page `/stays/:id`
  # comme pour le panneau. Tout ce qui se dit en mots, en dates ou en euros se
  # décide ici ; l'écran ne fait que poser et envoyer.
  #
  # Un geste renvoie la fiche ENTIÈRE à jour (`StaySheetResponse`) : un repas,
  # une activité ou une Pizza Party bougent aussi le total et le solde.
  class SheetProps
    STEPS = { "pending" => 0, "pre_confirmed" => 1, "confirmed" => 2 }.freeze
    PAYMENT_STATUSES = { "paid" => %w[ok Payé], "pending" => ["wait", "En attente"], "refunded" => %w[off Remboursé] }.freeze
    KITCHEN_STATUSES = { "inquiry" => %w[todo Info], "requested" => %w[pre Ferme], "confirmed" => %w[ok Confirmé],
                         "cancelled" => %w[no Annulé] }.freeze
    KITCHEN_ANSWERS = { "pending" => ["todo", "À valider"], "accepted" => %w[ok OK], "refused" => %w[no Refusé] }.freeze

    def initialize(stay:, view:, user:)
      @stay = Stay.includes(stay_items: :bookable, customer: []).find(stay.id).decorate
      @view = view
      @user = user
    end

    def to_h
      {
        id: stay.id,
        **header,
        facts: facts,
        contact: contact,
        pending_change: pending_change,
        money: money,
        composition: composition,
        activities: activities,
        timeline: timeline,
        kitchen: kitchen,
        services: services,
        cautions: cautions,
        parties: parties,
        bar: bar,
        notes: notes,
        billing: billing,
        reporting: { value: stay.category.to_s, options: pairs(Stay::CATEGORIES.map(&:reverse)), url: view.update_category_stay_path(stay) },
        actions: actions,
        editor: { direct_upload_url: view.rails_direct_uploads_url,
                  blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") }
      }
    end

    private

    attr_reader :stay, :view, :user

    # --- Qui, quand, où en est le dossier --------------------------------------

    def header
      platform = stay.primary_bookable&.try(:platform)
      lodgings = stay.lodging_bookings.filter_map { |booking| booking.lodging&.name }.uniq
      {
        over: ["Séjour ##{stay.id}", *lodgings].join(" · "),
        title: stay.display_name,
        platform: (platform if platform.in?(StayDecorator::PLATFORM_ICONS)),
        when: summary,
        canceled: stay.canceled?,
        step: STEPS.fetch(stay.status.to_s, 0),
        deposit: stay.amount_paid_cents.positive? ? "acompte reçu" : "acompte demandé",
        deadline: deadline,
        tags: tags
      }
    end

    def summary
      dates = "#{l(stay.arrival_date, '%A %-d')} → #{l(stay.departure_date, '%A %-d %B')}".upcase_first if stay.arrival_date && stay.departure_date
      nights = count(stay.nights_count, "nuit") if stay.nights_count.to_i.positive?
      [dates, nights, (count(headcount, "personne") if headcount.positive?)].compact.join(" · ")
    end

    # Mise au vert ou stage demandé en ligne : la réponse promise.
    def deadline
      promised = Stays::ResponseDeadline.for(stay)
      return if promised.nil?

      { kind: promised.overdue? ? "no" : (promised.near? ? "wait" : "todo"), label: promised.label }
    end

    # Ce qui sort de l'ordinaire : un apporteur et sa commission, une facture.
    def tags
      list = []
      list << { tone: "green", label: "Via #{stay.referral_label}", title: "Séjour apporté par #{stay.referral_label} (lien de réservation partenaire)" } if stay.referral_label.present?
      if (commission = stay.referral_commission)
        state = commission.due? ? "due" : "pas encore due (#{commission.pending_reasons.join(', ')})"
        list << { tone: "neutral", label: "Commission #{commission.rate_label} : #{euros(commission.amount_cents)}, #{state}",
                  title: "#{commission.rate_label} de l'hébergement (#{euros(commission.lodging_cents)} TVAC). Due quand le séjour est confirmé et entièrement payé." }
      end
      if stay.invoice_expected?
        list << { tone: stay.invoice_status == "sent" ? "green" : "yellow",
                  label: StayDecorator::INVOICE_BADGE_LABELS.fetch(stay.invoice_status, stay.invoice_status_label) }
      end
      list
    end

    def facts
      people = [(count(occupants[:adults], "adulte") if occupants[:adults].positive?),
                (count(occupants[:children], "enfant") if occupants[:children].positive?)].compact
      {
        arrival: moment(stay.arrival_date, stay.arrival_time_label),
        departure: moment(stay.departure_date, stay.departure_time_label),
        people: people.join(", ").presence,
        customer: stay.display_name,
        customer_url: view.customer_path(stay.customer),
        visit: ("#{visit}e séjour" if visit > 1)
      }
    end

    def moment(date, time) = [date ? l(date, "%a %-d").capitalize : nil, time].compact.join(" · ").presence

    # « 3e séjour » : un client qui revient se reçoit autrement. Séjours annulés
    # exclus, ce séjour compris.
    def visit
      return 0 unless real_customer? && stay.arrival_date

      @visit ||= stay.customer.stays.where.not(status: "canceled").where("arrival_date <= ?", stay.arrival_date).count
    end

    def contact
      { phone: public_contact[:phone], email: public_contact[:email],
        no_email: stay.no_contact_email?,
        page_url: (view.public_stay_path(stay.token, donottrack: 1) if stay.token.present?) }
    end

    # Ce que le client propose, face à ce qui est enregistré : rien n'est
    # appliqué tant que personne n'approuve.
    def pending_change
      change = stay.stay_change_requests.pending.order(created_at: :desc).first
      return if change.nil?

      delta = change.delta_cents.to_i
      {
        current_total: euros(stay.total_amount_cents.to_i),
        new_total: euros(change.new_total_cents.to_i),
        delta: "#{'+' if delta.positive?}#{euros(delta)}",
        refund: ({ iban: change.refund_iban, notice: StayChangeRequest::REFUND_NOTICE } if change.refund_expected?),
        current: stay.item_lines.map { |line| { label: line[:name], amount: line[:amount]&.to_s } },
        proposed: change.proposed_draft.quote.breakdown.map { |line| { label: line[:label], amount: euros(line[:amount_cents].to_i) } },
        approve_url: view.approve_change_request_stay_path(stay, change_request_id: change.id),
        refuse_url: view.refuse_change_request_stay_path(stay, change_request_id: change.id)
      }
    end

    # --- L'argent ----------------------------------------------------------------

    # Le solde porte sur l'EXIGIBLE : une activité à valider n'est pas due.
    def money
      payable = stay.payable_amount_cents
      waiting = stay.total_amount_cents.to_i - payable
      payments = stay.payments.order(:created_at).to_a
      voucher = stay.gift_voucher_redeemable_cents
      {
        total: euros(stay.total_amount_cents.to_i),
        waiting: ("− #{euros(waiting)}" if waiting.positive?),
        progress: payable.positive? ? (stay.amount_paid_cents * 100.0 / payable).round.clamp(0, 100) : nil,
        due: (euros(stay.balance_due_cents) if stay.payable_now?),
        payments: payments.map { |payment| payment_props(payment) },
        methods: pairs(Payment::STAY_METHOD_OPTIONS),
        # Un séjour venu d'une plateforme est encaissé par elle.
        default_method: stay.ota? ? Payment::OTA_METHOD : "bank_transfer",
        url: view.stay_payments_path(stay),
        voucher: ({ max: euros(voucher), url: view.stay_gift_voucher_redemptions_path(stay) } if voucher.positive?)
      }
    end

    def payment_props(payment)
      decorated = payment.decorate
      editable = payment.stay_id.present? && !payment.tranchesdevie? && !payment.gift_voucher? && !payment.bank_linked?
      kind, label = PAYMENT_STATUSES[payment.status]
      {
        id: payment.id,
        method: decorated.payment_method,
        status: ({ kind: kind, label: label } if kind),
        pending: payment.pending?,
        refunded: payment.refunded?,
        date: decorated.payment_date,
        date_title: decorated.payment_date_title,
        amount: decorated.amount,
        edit: (payment_edit(payment, decorated) if editable),
        source: (payment_source(payment) unless editable)
      }
    end

    def payment_edit(payment, decorated)
      { url: view.stay_payment_path(stay, payment),
        amount_cents: payment.amount_cents,
        paid_on: payment.paid_on&.iso8601,
        method: payment.payment_method,
        methods: pairs(Payment.stay_method_options_for(payment.payment_method, label: decorated.payment_method)),
        deletable: payment.deletable_from_stay? }
    end

    # Un paiement qui ne se modifie pas d'ici dit d'où il vient et où il se gère.
    def payment_source(payment)
      if payment.tranchesdevie?
        { text: "Pizza Party", link: link("Voir sur Tranches de Vie", payment.party_reservation&.external_admin_url), external: true }
      elsif payment.gift_voucher?
        redemption = payment.gift_voucher_redemption
        return if redemption.nil?

        code = redemption.gift_voucher.code
        { link: link("Bon #{code}", view.gift_voucher_path(redemption.gift_voucher)),
          cancel: { url: view.stay_gift_voucher_redemption_path(stay, redemption), code: code } }
      elsif payment.bank_linked?
        { text: payment.created_from_cash_entry? ? "Créé depuis la banque" : "Vu en banque",
          link: (link("Ligne ##{payment.cash_entry_id}", view.finance_cash_entry_path(payment.cash_entry_id)) if user&.can_read?(:accounts)) }
      end
    end

    # --- Ce qui compose le séjour ------------------------------------------------

    # Une ligne par élément, avec ce qu'il couvre et son montant. Toute
    # modification passe par le formulaire, qui vérifie la disponibilité.
    def composition
      lodging_lines + space_lines + outdoor_lines + linen_lines + meal_lines
    end

    def lodging_lines
      stay.lodging_bookings.map do |booking|
        people = [count(booking.adults.to_i, "adulte"), (count(booking.children, "enfant") if booking.children.to_i.positive?)].compact.join(", ")
        item("bed", booking.lodging&.name.presence || "Hébergement",
             [booking.decorate.date_range, (people unless booking == stay.extra_lodging_booking)], booking)
      end
    end

    def space_lines
      stay.space_bookings.map do |booking|
        decorated = booking.decorate
        item("room", stay.item_label(booking), [decorated.date_range, decorated.duration], booking)
      end
    end

    def outdoor_lines
      stay.camping_bookings.map { |c| item("tent", "Camping (#{c.kind})", [count(c.people, "personne"), view.outdoor_nights_label(c)], c) } +
        stay.van_bookings.map { |v| item("tent", "Van (#{count(v.vehicles, 'véhicule')})", [view.outdoor_nights_label(v)], v) } +
        stay.hamac_bookings.map { |h| item("tent", "#{h.label} × #{h.count}", [view.outdoor_nights_label(h)], h) }
    end

    def linen_lines
      stay.linen_orders.map do |linen|
        item("linen", linen.label, [count(linen.quantity, "lit"), ("compris dans le prix" if stay.linen_included?)], linen)
      end
    end

    # Un repas qui n'est qu'une demande d'info ne compte pas dans le total : son
    # statut le dit, plutôt qu'un écart inexpliqué entre les lignes et le total.
    def meal_lines
      stay.meals.map do |meal|
        title = [meal.label, (l(meal.date, "%A %-d") if meal.date)].compact.join(" · ")
        item("utensils", title, [meal.moment_label, count(meal.people, "couvert"), meal.notes.presence], meal,
             status: (["todo", "#{meal.status_label} · hors total"] unless meal.billable?))
      end
    end

    def item(icon, title, details, record, status: nil)
      { icon: icon, title: title, detail: details.map { |part| view.strip_tags(part.to_s) }.compact_blank.join(" · "),
        amount: stay.formatted_item_amount(record), status: (status_props(status) if status) }
    end

    def timeline
      steps = view.stay_timeline(stay)
      return [] if steps.size <= 2

      steps.map { |step| { title: step[:title], detail: step[:detail], note: step[:note] } }
    end

    # --- Activités ---------------------------------------------------------------

    def activities
      bookings = stay.experience_bookings
      {
        to_confirm: bookings.awaiting_outcome.count,
        outcomes_url: view.outcomes_experience_bookings_path,
        wishes: wishes,
        wish_note: stay.status == "confirmed" ? "Le séjour est confirmé : placer une activité prévient le client par email." : "Le séjour n'est pas encore confirmé : placer une activité n'envoie aucun email.",
        wish_url: view.stay_activity_wishes_path(stay),
        catalogue: catalogue,
        default_date: stay.arrival_date&.iso8601, default_people: stay.decorate.occupants.values.sum.nonzero?,
        tells_customer: tells_customer?,
        bookings: bookings.active.includes(:performed_by, experience_availability: { experience: :human }).map { |booking| booking_props(booking) },
        removed: bookings.where(status: "cancelled").includes(experience_availability: :experience).map do |booking|
          { id: booking.id, name: booking.experience.name, date: day(booking.experience_availability.available_on),
            restore_url: view.restore_experience_booking_path(booking) }
        end,
        url: view.stay_experience_bookings_path(stay)
      }
    end

    # Portée à plusieurs, une activité arrive avec les personnes à qui demander
    # qui l'anime.
    def catalogue
      Experience.for_user(user).includes(:human, :experience_carriers).order(:name).map do |experience|
        { value: experience.id.to_s, label: experience.name, performers: (performers(experience) if experience.shared?) }
      end
    end

    # Un souhait n'est ni réservé ni compté : on appelle le porteur, puis on le
    # place, le jour, l'heure et le nombre déjà remplis.
    def wishes
      stay.activity_wishes.to_place.includes(experience: :human).ordered.map do |wish|
        { id: wish.id, name: wish.name, carriers: wish.experience&.carrier_names,
          price: (money_label(wish.price) if wish.price), notes: wish.notes.presence,
          date: (wish.wished_on || stay.arrival_date)&.iso8601, starts_at: wish.starts_at, participants: wish.participants,
          performers: (performers(wish.experience) if wish.experience&.shared?),
          place_url: view.place_stay_activity_wish_path(stay, wish), url: view.stay_activity_wish_path(stay, wish) }
      end
    end

    def booking_props(booking)
      carrier = booking.carrier
      slot = booking.experience_availability
      team = !user&.restricted_to_own_activities?
      {
        id: booking.id,
        name: booking.experience.name,
        when: [day(slot.available_on), ShortHour.call(slot.starts_at)].compact.join(" à "),
        carrier: (AvatarProps.for(carrier) if carrier),
        # La durée prestée n'est dite que quand elle s'écarte du standard :
        # c'est elle qui paie le porteur.
        adjusted: ("#{booking.effective_duration} prestées" if booking.duration_adjusted?),
        standard: (ExperienceBooking.format_duration(booking.standard_duration_minutes) if booking.standard_duration_minutes),
        missing: ("Portée par #{booking.experience.carrier_names} : dis qui l'anime" if booking.performer_missing?),
        status: status_props(booking_status(booking)),
        participants: booking.participants,
        # Le jour et l'heure se changent tant qu'elle n'a pas eu lieu.
        slot: ({ date: slot.available_on.iso8601, starts_at: slot.time_label } if team && booking.movable?),
        duration: (booking.effective_duration.to_s if team),
        performers: (performers(booking.experience, booking.performed_by_id) if team && booking.experience.shared? && booking.carrier_statement.nil?),
        performer: booking.performed_by_id&.to_s,
        performer_required: booking.held?,
        # Une fois le jour passé, confirmer dit aussi « a eu lieu » et n'écrit pas
        # au client.
        confirm: ({ url: view.confirm_experience_booking_path(booking, from: "stay"),
                    title: confirm_title(booking) } if booking.pending?),
        url: view.experience_booking_path(booking)
      }
    end

    def confirm_title(booking)
      return "Confirmer qu'elle a eu lieu" unless booking.slot_in_the_future?

      tells_customer? ? "Le client est prévenu par email." : "Le client n'est pas prévenu."
    end

    # La même règle que `ExperienceBooking#tell_customer?`, au jour près.
    def tells_customer? = stay.status == "confirmed" && stay.customer&.email.present? && !stay.customer.catch_all?

    def booking_status(booking)
      if booking.pending? then ["wait", "À confirmer"]
      elsif booking.held? then ["ok", "A eu lieu"]
      elsif booking.no_show? then ["off", "N'a pas eu lieu"]
      else ["ok", "Confirmée"]
      end
    end

    def performers(experience, selected = nil)
      people = (experience.carrier_people + [Human.including_inactive.find_by(id: selected)]).compact.uniq
      people.map { |human| { id: human.id, name: human.name } }
    end

    # --- Cuisine, services, cautions, Pizza Party, bar ---------------------------

    # La composition dit CE QUI est commandé ; ici, où en est chaque demande et
    # qui s'en charge. Le suivi se tient sur /kitchen.
    def kitchen
      orders = MealOrderDecorator.decorate_collection(stay.meal_orders.includes(:responsible_human).chronological.to_a)
      # Un service refusé dont la date approche est à COUVRIR : il faut prévoir
      # autre chose, Claudy ne crée aucun remplacement à notre place.
      uncovered = orders.select { |order| order.refused? && !order.cancelled? && (order.date.nil? || order.date >= Date.current) }
      {
        new_url: view.new_kitchen_order_path(stay_id: stay.id),
        url: view.kitchen_orders_path,
        uncovered: uncovered.map { |order| { id: order.id, label: "#{order.date_label} : #{order.label}", reason: order.reason } },
        orders: orders.map { |order| kitchen_order(order) }
      }
    end

    def kitchen_order(order)
      statuses = [KITCHEN_STATUSES[order.status.to_s]]
      statuses << KITCHEN_ANSWERS[order.validation.to_s] unless order.cancelled? && order.pending?
      { id: order.id, label: order.label, date: order.date_label,
        responsible: order.responsible_missing? ? nil : order.responsible_label,
        notes: order.notes.presence, reason: order.reason, trio: order.trio_discounted?,
        statuses: statuses.compact.map { |status| status_props(status) },
        shopping_url: (view.shopping_list_kitchen_order_path(order) if %w[buffet apero].include?(order.family)) }
    end

    def services
      lines = stay.service_lines.ordered.to_a
      {
        total: (euros(lines.sum(&:amount_cents)) if lines.any?),
        lines: lines.map { |line| { id: line.id, label: line.label, amount: money_label(line.amount), url: view.stay_service_line_path(stay, line) } },
        catalogue: Service.ordered.map do |service|
          priced = service.price_cents.present?
          { value: service.id, label: priced ? "#{service.name}, #{money_label(service.price)}" : service.name,
            name: service.name, amount_cents: service.price_cents }
        end,
        url: view.stay_service_lines_path(stay)
      }
    end

    def cautions
      { url: view.stay_cautions_path(stay), items: stay.cautions.ordered.map { |caution| caution_props(caution) } }
    end

    def caution_props(caution)
      status = if caution.returned?
                 ["off", "Rendue le #{l(caution.returned_at.to_date, '%-d %B')}"]
               elsif caution.held?
                 ["ok", "Reçue #{StayCaution::RECEIVED_METHODS[caution.received_method]} le #{l(caution.received_at.to_date, '%-d %B')}"]
               else
                 ["wait", "À recevoir"]
               end
      { id: caution.id, label: caution.label, amount: money_label(caution.amount), notes: caution.notes.presence,
        status: status_props(status), received: caution.received_at.present?, held: caution.held? && !caution.returned?,
        url: view.stay_caution_path(stay, caution) }
    end

    def parties
      configured = TranchesDeVie::Client.configured?
      parties = stay.party_reservations.ordered.to_a
      { configured: configured,
        url: view.stay_party_reservations_path(stay),
        sync_url: (view.sync_stay_party_reservations_path(stay) if parties.any? && configured),
        items: parties.map { |party| party_props(party) } }
    end

    def party_props(party)
      status = if !party.active?
                 ["no", party.external_refunded_at ? "#{party.status_label} le #{l(party.external_refunded_at.to_date, '%-d %B')}" : party.status_label]
               elsif party.paid_with_stay? then ["ok", "Réglée avec le séjour"]
               elsif !party.paid? then ["wait", "Pas encore payée sur Tranches de Vie"]
               else ["ok", "Payée sur Tranches de Vie"]
               end
      { id: party.id, label: party.summary.presence || "Pizza Party", number: party.external_number.presence,
        amount: money_label(party.price), status: status_props(status), active: party.active?,
        paid_with_stay: party.paid_with_stay?, admin_url: party.external_admin_url.presence,
        url: view.stay_party_reservation_path(stay, party) }
    end

    def bar
      lines = stay.bar_consumptions.ordered.to_a
      { total: (euros(lines.sum(&:price_cents)) if lines.any?),
        lines: lines.map { |line| { id: line.id, label: "#{line.quantity} × #{line.label}", amount: money_label(line.price) } },
        photos: stay.bar_sheet_photos.attachments.size,
        url: view.stay_bar_sheet_path(stay) }
    end

    # --- Notes, facturation, gestes ----------------------------------------------

    def notes
      { internal: note(stay.internal_notes, stay.note_last_edit, view.update_notes_stay_path(stay)),
        public: note(stay.public_notes, stay.public_note_last_edit, view.update_public_notes_stay_path(stay)) }
    end

    def note(rich_text, edit, url)
      html = rich_text&.body&.to_html
      { html: (html if Stays::InternalNote.present?(html)), url: url,
        edited: ([edit[:by].presence, l(edit[:at].to_date, "%A %-d %B")].compact.join(" · ") if edit) }
    end

    def billing
      statuses = [["Non requise", "none"]] + Stay::INVOICE_STATUSES.map(&:reverse)
      booking = stay.primary_bookable
      {
        transfer: (transfer_notice if stay.transfer_notice_pending?),
        # « Non requise » = `none` : une liste cherchable n'affiche pas un vide.
        status: { value: stay.invoice_status.presence || "none", options: pairs(statuses), url: view.update_invoice_status_stay_path(stay) },
        note: note(stay.accounting_notes, stay.accounting_note_last_edit, view.update_accounting_notes_stay_path(stay)),
        reassign: { url: view.reassign_customer_path(stay.customer), search_url: view.search_customers_path,
                    first_name: booking.try(:firstname), last_name: booking.try(:lastname), phone: booking.try(:phone),
                    group: booking.try(:group_name).presence }
      }
    end

    # Virement signalé par le client depuis sa page, pas encore arrivé.
    def transfer_notice
      partial = " (partiel, il manque #{stay.formatted_transfer_shortfall})" if stay.transfer_shortfall_cents.positive?
      "Virement signalé par le client le #{stay.formatted_transfer_notified_on} : #{stay.formatted_transfer_notified_amount}#{partial}. Pas encore arrivé sur le compte."
    end

    def actions
      {
        status: stay.status.to_s,
        hint: hint,
        edit_url: view.edit_stay_path(stay),
        duplicate_url: view.new_stay_path(duplicate_from: stay.id),
        status_url: view.update_status_stay_path(stay),
        pre_confirm_url: (view.pre_confirm_stay_path(stay) if stay.can_pre_confirm?),
        refuse_url: (view.refuse_stay_path(stay) if stay.can_refuse?),
        email: ({ url: view.send_confirmation_email_stay_path(stay), label: "#{stay.confirmation_email_button_label.delete("✉").strip} de confirmation" } if stay.can_resend_confirmation_email?),
        past: (past_confirmation if stay.ask_email_on_confirm?)
      }
    end

    # Ce que fera l'action principale, dit avant de cliquer.
    def hint
      if stay.canceled? then "Réactiver remet le séjour en attente."
      elsif stay.status == "confirmed" then stay.can_resend_confirmation_email? ? stay.confirmation_email_hint : "Séjour confirmé."
      elsif stay.ask_email_on_confirm? then "Séjour déjà passé : on te demandera s'il faut écrire au client."
      elsif real_customer? && stay.customer.email.present? then "Confirmer envoie l'email de confirmation à #{public_contact[:name]}."
      else "Confirmer n'écrit à personne : pas d'adresse client."
      end
    end

    # Confirmer un séjour déjà passé est une régularisation : on demande s'il
    # faut écrire au client (Michael, 2026-10-13).
    def past_confirmation
      sent = stay.confirmation_email_sent_at
      { ended: day(stay.departure_date), email: stay.customer.email, sent: (day(sent.to_date) if sent) }
    end

    # --- Petits outils -----------------------------------------------------------

    def occupants = @occupants ||= stay.occupants
    def headcount = occupants[:adults] + occupants[:children]
    def public_contact = @public_contact ||= stay.public_contact
    def real_customer? = stay.customer.present? && !stay.customer.catch_all?

    def l(date, format) = I18n.l(date, format: format)
    def day(date) = (l(date, "%-d %B %Y") if date)
    def euros(cents) = money_label(Money.new(cents))
    def money_label(money) = view.humanized_money_with_symbol(money)
    def count(number, word) = "#{number} #{word}#{'s' if number.to_i > 1}"
    def pairs(list) = list.map { |label, value| { value: value.to_s, label: label } }
    def link(label, url) = ({ label: label, url: url } if url.present?)
    def status_props(pair) = { kind: pair[0], label: pair[1] }
  end
end
