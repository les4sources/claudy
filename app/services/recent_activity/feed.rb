# Le fil « Activité récente » pour son écran React
# (app/frontend/pages/pages/recent_activity.tsx) : une phrase par événement
# (« La réservation de … a été mise à jour »), groupée par jour, du plus récent
# au plus ancien. Remplace les 22 partiels `public_activity/*`.
#
# Un objet disparu depuis ne se raconte plus, sauf quand l'événement EST sa
# suppression : on le relit alors sans le filtre des supprimés, sans lien,
# puisque sa fiche n'existe plus.
module RecentActivity
  class Feed
    ICONS = {
      "Booking" => "bed", "SpaceBooking" => "room", "Event" => "star", "Gathering" => "users",
      "GatheringAction" => "check", "AgendaItem" => "list", "Decision" => "book", "Comment" => "chat"
    }.freeze

    PRELOADS = {
      "Booking" => [:lodging, { reservations: :room }],
      "SpaceBooking" => [{ space_reservations: :space }],
      "Gathering" => [:gathering_category],
      "GatheringAction" => %i[gathering assignees],
      "AgendaItem" => %i[gathering author],
      "Comment" => [:commentable, :rich_text_body, { author: :human }]
    }.freeze

    def initialize(activities:, view:, today: Date.current)
      @activities = activities.to_a
      @view = view
      @today = today
    end

    def days
      @activities.group_by { |activity| activity.created_at.to_date }.filter_map do |date, activities|
        entries = activities.filter_map { |activity| entry(activity) }
        { key: date.iso8601, label: day_label(date), entries: entries } if entries.any?
      end
    end

    private

    attr_reader :view

    def entry(activity)
      type = activity.trackable_type
      action = activity.key.to_s.split(".").last
      return unless ICONS.key?(type) && %w[create update destroy].include?(action)

      record = records(type, deleted: action == "destroy")[activity.trackable_id]
      told = record && send("tell_#{type.underscore}", record, action)
      return unless told

      told[:href] = nil if action == "destroy"
      { id: activity.id, icon: ICONS[type], at: hour(activity.created_at), before: told[:before], label: told[:label].to_s,
        href: told[:href], platform: told[:platform], after: told[:after], detail: Array(told[:detail]).compact_blank.join(" · ").presence }
    end

    # Une requête par type d'objet, pas une par ligne du fil.
    def records(type, deleted:)
      @records ||= {}
      @records[[type, deleted]] ||= begin
        ids = @activities.select { |activity| activity.trackable_type == type }.map(&:trackable_id).uniq
        model = type.constantize
        (deleted ? model.unscoped : model).where(id: ids).includes(PRELOADS.fetch(type, [])).index_by(&:id)
      end
    end

    # --- Une phrase par type : `before`, l'objet (`label`), `after` ----------

    def tell_booking(record, action)
      told = { label: customer(record), href: view.booking_path(record), platform: ota_platform(record),
               detail: [dates(record.from_date, record.to_date), booking_place(record)] }
      if action == "create"
        return told.merge(before: nil, after: "a envoyé une demande de réservation depuis le formulaire en ligne") if record.from_web?

        return told.merge(before: "Nouvelle réservation pour")
      end
      told.merge(before: "La réservation de", after: changed(action, "mise à jour", "supprimée"))
    end

    def tell_space_booking(record, action)
      told = { label: customer(record), href: view.space_booking_path(record),
               detail: [dates(record.from_date, record.to_date), names(record.space_reservations.map(&:space))] }
      return told.merge(before: "Nouvelle réservation d’espaces pour") if action == "create"

      told.merge(before: "La réservation d’espaces de", after: changed(action, "mise à jour", "supprimée"))
    end

    def tell_event(record, action)
      after = action == "create" ? "a été ajouté" : changed(action, "mis à jour", "supprimé")
      { before: "L’événement", label: record.name, href: view.event_path(record), after: after, detail: [dates(record.starts_at&.to_date, record.ends_at&.to_date)] }
    end

    def tell_gathering(record, action)
      gathering = record.decorate
      after = action == "create" ? "a été ajouté" : changed(action, "mis à jour", "supprimé")
      { before: "Le rassemblement", label: gathering.display_name, href: view.gathering_path(record), after: after,
        detail: [dates(record.starts_at.to_date, record.ends_at.to_date)] }
    end

    def tell_gathering_action(record, action)
      { before: { "create" => "Action décidée :", "update" => "Action mise à jour :", "destroy" => "Action supprimée :" }[action],
        label: record.label, href: record.gathering && view.gathering_path(record.gathering),
        detail: [(names(record.assignees) if action == "create")] }
    end

    def tell_agenda_item(record, action)
      { before: { "create" => "Point ajouté à l’ordre du jour :", "update" => "Point de l’ordre du jour mis à jour :",
                  "destroy" => "Point retiré de l’ordre du jour :" }[action],
        label: record.title, href: record.gathering && view.gathering_path(record.gathering),
        after: ("par #{author_name(record.author)}" if action == "create") }
    end

    def author_name(human) = human&.name || "—"

    def tell_decision(record, action)
      { before: { "create" => "Décision consignée :", "update" => "Décision mise à jour :", "destroy" => "Décision supprimée :" }[action],
        label: record.title, href: view.decision_path(record),
        after: ("par #{author_name(record.recorded_by)}" if action == "create"),
        detail: [(record.summary if action == "create")] }
    end

    def tell_comment(record, _action)
      return if record.commentable.nil?

      { before: "#{record.author_label} a commenté", label: record.commentable_label, href: record.target_path,
        detail: [record.body.to_plain_text.strip.truncate(200)] }
    end

    def changed(action, updated, destroyed) = "a été #{action == 'destroy' ? destroyed : updated}"

    # `Booking#name`, pas celui du décorateur : lui rend du HTML (l'icône de la
    # plateforme), qui s'écrirait en toutes lettres à l'écran.
    def customer(booking) = booking.group_name.presence || booking.name

    # Airbnb ou Booking.com : l'écran montre leur logo à côté du nom.
    def ota_platform(booking) = booking.platform.presence_in(Stay::OTA_PLATFORMS)

    # « 10 janvier 2027 », « du 8 au 10 janvier 2027 », « du 30 janvier au 2 février 2027 ».
    def dates(from, to)
      return if from.nil?

      last = I18n.l(to || from, format: "%-d %B %Y")
      return last if to.nil? || from == to

      first = I18n.l(from, format: from.year != to.year ? "%-d %B %Y" : (from.month == to.month ? "%-d" : "%-d %B"))
      "du #{first} au #{last}"
    end

    def booking_place(booking)
      booking.lodging&.name.presence || names(booking.reservations.map(&:room))
    end

    def names(records) = records.compact.map(&:name).uniq.join(", ").presence

    def day_label(date)
      return "Aujourd’hui" if date == @today
      return "Hier" if date == @today - 1

      I18n.l(date, format: "%A %-d %B").upcase_first
    end

    def hour(time) = time.strftime("%-Hh%M")
  end
end
