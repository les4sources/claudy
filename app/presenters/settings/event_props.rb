module Settings
  # Les événements : la liste, la fiche et son formulaire. L'onglet Comptabilité
  # vient de `Settings::EventAccountsProps`.
  class EventProps < BaseProps
    STATES = { nil => "Tous", "page" => "Avec page web", "sans-page" => "Sans page web" }.freeze

    def index(state:)
      scopes = { nil => Event.all, "page" => Event.with_web_page, "sans-page" => Event.without_web_page }
      events = scopes.fetch(state).includes(:event_category).order(starts_at: :desc).to_a
      {
        events: events.map { |event| row(event) },
        # Après la page : Plausible ne retient jamais la liste.
        visits: deferred_visits { |stats| by_event(events, stats) },
        states: STATES.map { |value, label| { label: label, count: scopes.fetch(value).count, href: view.events_path(state: value), current: value == state } },
        urls: { new: view.new_event_path, categories: view.event_categories_path }
      }
    end

    # `accounts` : l'onglet Comptabilité, à la place des informations.
    def show(event, current_user:, accounts: false)
      {
        event: { name: event.name, moment: moment(event), status: Gatherings::Moment.new(event).status, category: category(event.event_category) },
        accounts: (EventAccountsProps.new(view: view, event: event, current_user: current_user).to_h if accounts),
        info: (info(event, current_user) unless accounts),
        **(!accounts && event.web_page_url ? { visits: deferred_visits { |stats| stats.detail(event.web_page_path) } } : {}),
        urls: {
          index: view.events_path, information: view.event_path(event), accounts: view.event_path(event, tab: "comptabilite"),
          edit: view.edit_event_path(event), duplicate: view.duplicate_event_path(event), destroy: view.event_path(event),
          agenda: view.root_path(date: event.starts_at.to_date)
        }
      }
    end

    # `source` : l'événement qu'on duplique. Rien n'est enregistré avant l'envoi.
    def form(event, source: nil)
      shell = form_shell(event, index: view.events_path)
      weights = event.event_organizers.to_h { |organizer| [organizer.human_id, organizer.weight] }
      {
        event: {
          name: field(event.name), event_category_id: field(event.event_category_id), url: field(event.url),
          **dates(event), attendees: field(event.attendees), sales_amount_cents: event.sales_amount_cents,
          team_id: field(event.team_id), organizer_share_percent: field(event.organizer_share_percent),
          location: field(event.location), web_page_url: field(event.web_page_url), notes_html: rich_html(event.notes)
        },
        # Une ligne plutôt qu'un objet : l'identifiant d'une personne n'est pas une clé.
        organizers: weights.map { |human_id, weight| { id: human_id, weight: weight } },
        people: (Human.all.to_a | event.organizers.to_a).map { |human| pick(human) },
        categories: EventCategory.order(:name).map { |category| { value: category.id.to_s, label: category.name, color: category.color } },
        teams: records_with(event.team, Team.ordered),
        general_share_percent: Pricing::Catalog.event_organizer_share_percent,
        source: (source && { id: source.id, name: source.name }),
        editor: editor,
        **shell, urls: shell[:urls].merge(back: event.persisted? ? view.event_path(event) : view.events_path)
      }
    end

    private

    def row(event)
      {
        id: event.id, name: event.name, url: view.event_path(event), moment: moment(event), category: category(event.event_category),
        signup_url: event.url.presence, web_page_url: event.web_page_url,
        attendees: event.attendees, sales_cents: event.sales_amount_cents
      }
    end

    def info(event, current_user)
      {
        starts_on: bound(event, event.starts_at), ends_on: bound(event, event.ends_at),
        signup_url: event.url.presence, attendees: event.attendees, sales_cents: event.sales_amount_cents,
        location: event.location.presence, notes_html: (event.notes.to_s if event.notes.present?),
        web_page: (event.web_page_url && { url: event.web_page_url, stats_url: Plausible::Client.dashboard_url(event.web_page_path) }),
        thread: Comments::ThreadProps.new(commentable: event, current_user: current_user, view: view).to_h
      }
    end

    # Ce que Plausible compte, ou la raison pour laquelle il ne compte rien.
    # Inertia évalue le bloc dans le contrôleur : rien d'ici n'y est appelé.
    def deferred_visits(&read)
      InertiaRails.defer do
        { data: read.call(Plausible::PageVisits.new), error: nil }
      rescue Plausible::Client::Error => e
        { data: nil, error: e.message }
      end
    end

    # Une ligne plutôt qu'un objet : l'identifiant d'un événement n'est pas une clé.
    def by_event(events, stats)
      paged = events.select(&:web_page_url)
      totals = stats.totals(paged.map(&:web_page_path))
      paged.map { |event| { id: event.id, visitors: totals.fetch(event.web_page_path) } }
    end

    # « Toute la journée » : l'heure n'apprend rien, elle ne s'écrit pas.
    def moment(event)
      return Gatherings::Moment.new(event).label unless event.all_day? && event.starts_at == event.ends_at

      long_date(event.starts_at)
    end

    def bound(event, time)
      event.all_day? ? I18n.l(time, format: "%A %-d %B %Y") : "#{I18n.l(time, format: '%A %-d %B %Y')} à #{ShortHour.call(time.strftime('%H:%M'))}"
    end

    # Une heure vide dit « toute la journée ». Une copie a des heures sans date :
    # elles sont dans les champs du formulaire (`Events::DuplicateService`).
    def dates(event)
      { starts_at_date: event.starts_at, ends_at_date: event.ends_at }.transform_values { |time| field(time&.to_date) }
        .merge({ starts_at_time: event.starts_at, ends_at_time: event.ends_at }.transform_values { |time| event.all_day? ? "" : time&.strftime("%H:%M").to_s })
        .merge({ starts_at_time: event.starts_at_time, ends_at_time: event.ends_at_time }.compact_blank)
    end

    def category(category) = category && { name: category.name, color: category.color, url: view.edit_event_category_path(category) }
  end
end
