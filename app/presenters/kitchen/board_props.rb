# frozen_string_literal: true

module Kitchen
  # Les données de la page Cuisine en React (app/frontend/pages/kitchen/orders/
  # index.tsx). Le contrôleur choisit les demandes et les range par statut ; ici
  # on les met en mots, avec les gestes que CETTE vue propose. Les montants ne
  # sortent que dans la vue Accueil.
  class BoardProps
    FAMILY_FILTERS = [["repas", "Repas"], ["buffet", "Buffets"], ["apero", "Apéros"]].freeze

    # Les sections qui ne demandent rien à la cuisine : en cartes, côte à côte.
    SIDE = { kitchen: %w[inquiry to_cover] }.freeze

    # `sections` : [[statut, demandes décorées], …] ; `rows` : une archive.
    # L'une ou l'autre, jamais les deux.
    def initialize(view:, helpers:, user:, counts:, family_counts:, filters:, humans:, total_cents: nil,
                   sections: nil, rows: nil, old_archives: false)
      @view = view
      @helpers = helpers
      @user = user
      @counts = counts
      @family_counts = family_counts
      @filters = filters
      @humans = humans
      @total_cents = total_cents
      @sections = sections
      @rows = rows
      @old_archives = old_archives
    end

    def to_h
      {
        today: l(Date.current, "%A %-d %B").capitalize,
        view: view,
        phrase: phrase,
        waiting: (waiting if sections),
        views: views,
        filters: filter_choices,
        sections: sections ? board_sections : [archive_section],
        total_cents: (total_cents if view == :reception && sections),
        archives: archives,
        old_archives_url: (h.kitchen_orders_path(view: :past, old_archives: 1) if view == :past && !old_archives),
        people: humans.map { |human| AvatarProps.for(human).merge(id: human.id) },
        urls: { board: h.kitchen_orders_path, new_order: h.new_kitchen_order_path,
                reporting: h.kitchen_reporting_path, stay_search: h.stay_search_kitchen_orders_path }
      }
    end

    private

    attr_reader :view, :user, :counts, :family_counts, :filters, :humans, :total_cents, :sections, :rows, :old_archives

    def h = @helpers
    def l(date, format) = I18n.l(date, format: format)
    def plural(count, noun) = "#{count} #{noun}#{'s' if count > 1}"

    # --- En-tête ----------------------------------------------------------------

    def phrase
      return archive_title if sections.nil?
      return "Les repas des groupes, du premier coup de fil au service." if view == :reception

      today = Date.current
      covers = ->(status) { orders_in(status).select { |o| o.object.date == today }.sum { |o| o.object.people.to_i } }
      planned, waiting = covers.call("planned"), covers.call("to_validate")
      first = user&.linked_human&.name.to_s.split.first
      sentence =
        if planned.positive?
          "aujourd’hui, #{plural(planned, 'couvert')} prévu#{'s' if planned > 1}" \
            "#{", et #{waiting} de plus si tu dis oui" if waiting.positive?}."
        elsif waiting.positive?
          "aujourd’hui, #{plural(waiting, 'couvert')} si tu dis oui."
        else
          "rien à servir aujourd’hui."
        end
      first ? "#{first}, #{sentence}" : sentence.upcase_first
    end

    # Une chose à faire par ligne : c'est elle qui allume la fenêtre du logo.
    def waiting
      if view == :kitchen
        [("#{plural(orders_in('to_validate').size, 'demande')} à valider" if orders_in("to_validate").any?)].compact
      else
        [("#{plural(orders_in('to_cover').size, 'demande')} à couvrir" if orders_in("to_cover").any?),
         ("#{plural(orders_in('inquiry').size, 'demande')} à relancer" if orders_in("inquiry").any?)].compact
      end
    end

    def orders_in(status) = sections.to_h.fetch(status, [])

    def views
      OrdersController::VIEWS.map do |entry|
        todo = counts[entry[:key]]
        { label: entry[:title], href: h.kitchen_orders_path(view: entry[:key]), current: entry[:key] == view,
          count: (todo if todo.positive?),
          title: entry[:key] == :kitchen ? "#{todo} à valider" : "#{todo} à relancer ou couvrir" }
      end
    end

    # La famille dans la vue Cuisine (qui cuisine quoi), l'origine dans la vue
    # Accueil (qui relancer), rien ailleurs.
    def filter_choices
      case view
      when :kitchen
        { label: "Montrer",
          items: [filter_item(:family, nil, "Tout")] +
                 FAMILY_FILTERS.map { |value, label| filter_item(:family, value, label, count: family_counts[value]) } }
      when :reception
        { label: "Origine",
          items: [filter_item(:origin, nil, "Toutes origines")] +
                 MealOrder::ORIGINS.map { |value| filter_item(:origin, value, MealOrder::ORIGIN_LABELS[value]) } }
      end
    end

    def filter_item(name, value, label, count: nil)
      { label: label, count: count, current: filters[name] == value,
        href: h.kitchen_orders_path({ view: view, name => value,
                                      responsible_human_id: filters[:responsible_human_id] }.compact) }
    end

    def archives
      OrdersController::ARCHIVE_VIEWS.map do |entry|
        { label: entry[:title], href: h.kitchen_orders_path(view: entry[:key]), current: entry[:key] == view,
          count: counts[entry[:key]] }
      end
    end

    def archive_title = OrdersController::ARCHIVE_VIEWS.find { |entry| entry[:key] == view }[:title]

    # --- Sections ---------------------------------------------------------------

    def board_sections
      sections.map do |status, orders|
        side = SIDE.fetch(view, []).include?(status)
        {
          status: status,
          pill: { kind: KitchenHelper::BOARD_STATUS_UI[status], label: MealOrder::BOARD_STATUS_LABELS[status] },
          title: side ? orders.size.to_s : plural(orders.size, status == "planned" ? "service" : "demande"),
          hint: (h.board_section_hint(view, status).tr("'", "’") unless side),
          layout: side ? "cards" : "table",
          columns: columns(status),
          groups: groups(orders, status, by_day: view == :kitchen && status == "planned")
        }
      end
    end

    def archive_section
      { status: view.to_s, pill: nil, title: archive_title, hint: nil, layout: "table", columns: columns(nil),
        groups: groups(rows, nil) }
    end

    def columns(status)
      h.board_columns(view, status).map { |key| { key: key, title: KitchenHelper::BOARD_COLUMN_TITLES[key].tr("'", "’") } }
    end

    # « Prévu » se lit jour par jour côté cuisine, avec les couverts du jour.
    def groups(orders, status, by_day: false)
      return [] if orders.empty?
      return [{ key: "all", title: nil, detail: nil, orders: orders.map { |o| order_props(o, status) } }] unless by_day

      orders.group_by { |order| order.object.date }.map do |day, orders_of_day|
        covers = orders_of_day.sum { |order| order.object.people.to_i }
        title, precise = day_words(day)
        { key: day&.iso8601 || "none", title: title,
          detail: [precise, ("#{orders_of_day.size} services" if orders_of_day.size > 1), plural(covers, "couvert")].compact.join(" · "),
          orders: orders_of_day.sort_by { |o| [GridSubmission::MOMENTS.index(o.object.moment) || 0, o.object.id] }.map { |o| order_props(o, status) } }
      end
    end

    def day_words(day)
      return ["Sans date", nil] if day.nil?
      return ["Aujourd’hui", l(day, "%A %-d").downcase] if day == Date.current
      return ["Demain", l(day, "%A %-d").downcase] if day == Date.current + 1

      [l(day, this_year?(day) ? "%A %-d %B" : "%A %-d %B %Y").capitalize, nil]
    end

    def this_year?(day) = day.year == Date.current.year

    # --- Une demande ------------------------------------------------------------

    def order_props(order, status)
      record = order.object
      {
        id: record.id,
        date: date_words(record),
        moment: record.moment_label,
        client: order.client_label,
        stay: ({ id: record.stay_id, url: h.stay_path(record.stay_id) } if record.stay_id),
        # Sans séjour, d'où vient la demande dit qui rappeler.
        origin: ["sans séjour", record.origin_short_label].compact_blank.join(" · "),
        label: record.label,
        trio: record.trio_discounted?,
        warnings: record.past? ? [] : record.warnings,
        notes: record.notes.presence,
        people: record.people,
        responsible: (AvatarProps.for(record.responsible_human) if record.responsible_human),
        requested_at: order.requested_at_label,
        stale: order.stale_request?,
        client_status: { kind: KitchenHelper::CLIENT_STATUS_UI.fetch(record.status.to_s, "off"), label: record.status_label },
        reason: order.reason,
        price_cents: (record.price_cents.to_i if view == :reception),
        waiting_for: ("Réponse de #{order.responsible_label}" if record.pending? && record.responsible_human),
        explanation: explanation(order, status),
        muted: record.cancelled? || record.past?,
        gestures: gestures(order, status),
        menu: menu(order),
        urls: urls(record)
      }
    end

    def date_words(record)
      date = record.date
      return { main: "Sans date", sub: nil } if date.nil?

      near = [l(date, "%A %-d").downcase, record.moment_label&.downcase].compact.join(" · ")
      if date == Date.current
        { main: record.moment.to_s == "soir" ? "Ce soir" : "Aujourd’hui", sub: near }
      elsif date == Date.current + 1
        { main: "Demain", sub: near }
      else
        { main: l(date, this_year?(date) ? "%a %-d %B" : "%a %-d %B %Y").capitalize, sub: record.moment_label&.downcase }
      end
    end

    # La phrase d'une carte : pourquoi il n'y a rien à faire ici.
    def explanation(order, status)
      case status
      when "inquiry"
        who = order.responsible_missing? ? "La cuisine" : order.responsible_label.split.first
        "#{who} a dit oui, le client n’a pas encore décidé. Rien à préparer."
      when "to_cover"
        "La cuisine a dit non#{" : « #{order.reason} »" if order.reason}. L’accueil s’en occupe."
      end
    end

    # Les boutons de la ligne, ceux du métier qui regarde. Le reste est dans « ⋯ ».
    def gestures(order, status)
      record = order.object
      return [] if record.cancelled? || record.past?

      case [view, status]
      when [:kitchen, "to_validate"]
        # Personne ne s'en charge : on nomme d'abord quelqu'un (ce qui vaut
        # acceptation pour un buffet ou un apéro).
        [order.responsible_missing? ? "take" : (mine?(record) ? "accept_mine" : "accept"),
         ("refuse" if record.pending?)].compact
      when [:reception, "inquiry"] then %w[firm cancel]
      when [:reception, "planned"] then record.requested? ? %w[confirm] : []
      when [:reception, "to_cover"] then %w[assign cancel]
      else []
      end
    end

    def mine?(record) = user&.linked_human.present? && record.responsible_human == user.linked_human

    def menu(order)
      record = order.object
      closed = record.cancelled? || record.past?
      {
        attach: record.orphan?,
        # Le statut CLIENT, pour ce que les boutons ne couvrent pas : revenir en
        # arrière, confirmer depuis la cuisine.
        statuses: closed ? [] : (%w[inquiry requested confirmed] - [record.status]).map { |s| { value: s, label: MealOrder::STATUS_LABELS[s] } },
        cancel: !closed,
        assign: (record.responsible_human ? "Confier à quelqu’un d’autre…" : "Je m’en charge…" unless closed),
        withdraw: record.accepted? && !record.past?,
        shopping: %w[buffet apero].include?(record.family),
        delete_text: order.delete_confirmation
      }
    end

    def urls(record)
      { edit: h.edit_kitchen_order_path(record), refusal: h.new_refusal_kitchen_order_path(record),
        status: h.status_kitchen_order_path(record), assign: h.assign_kitchen_order_path(record),
        accept: h.accept_kitchen_order_path(record), attach: h.attach_kitchen_order_path(record),
        shopping: h.shopping_list_kitchen_order_path(record),
        destroy: h.kitchen_order_path(record, { view: view, family: filters[:family], origin: filters[:origin],
                                                responsible_human_id: filters[:responsible_human_id] }.compact) }
    end
  end
end
