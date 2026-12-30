module Settings
  # Les événements : la liste, la fiche et son formulaire. L'onglet Comptabilité
  # vient de `Settings::EventAccountsProps`.
  class EventProps < BaseProps
    STATES = { nil => "Tous", "published" => "Publiés sur le site", "draft" => "Brouillons" }.freeze

    def index(state:)
      scopes = { nil => Event.all, "published" => Event.published, "draft" => Event.draft }
      {
        events: scopes.fetch(state).includes(:event_category).order(starts_at: :desc).map { |event| row(event) },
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
          summary: field(event.summary), location: field(event.location), price_text: field(event.price_text),
          video_url: field(event.video_url), notes_html: rich_html(event.notes), public_description_html: rich_html(event.public_description),
          image_url: image_url(source || event), slug: event.persisted? ? event.suggested_slug : field(event.slug)
        },
        # Une ligne plutôt qu'un objet : l'identifiant d'une personne n'est pas une clé.
        organizers: weights.map { |human_id, weight| { id: human_id, weight: weight } },
        people: (Human.all.to_a | event.organizers.to_a).map { |human| pick(human) },
        categories: EventCategory.order(:name).map { |category| { value: category.id.to_s, label: category.name, color: category.color } },
        teams: records_with(event.team, Team.ordered),
        general_share_percent: Pricing::Catalog.event_organizer_share_percent,
        summary_max: Event::SUMMARY_MAX_LENGTH,
        # Publié, son adresse est figée.
        published_path: (event.public_path if event.published?),
        source: (source && { id: source.id, name: source.name }),
        editor: editor,
        **shell, urls: shell[:urls].merge(back: event.persisted? ? view.event_path(event) : view.events_path)
      }
    end

    private

    def row(event)
      {
        id: event.id, name: event.name, url: view.event_path(event), moment: moment(event), category: category(event.event_category),
        signup_url: event.url.presence, public_path: (event.public_path if event.published?),
        attendees: event.attendees, sales_cents: event.sales_amount_cents
      }
    end

    def info(event, current_user)
      {
        starts_on: bound(event, event.starts_at), ends_on: bound(event, event.ends_at),
        signup_url: event.url.presence, attendees: event.attendees, sales_cents: event.sales_amount_cents,
        image_url: image_url(event), notes_html: (event.notes.to_s if event.notes.present?),
        public: { location: event.location.presence, price: event.price_text.presence, summary: event.summary.presence,
                  description_html: (event.public_description.to_s if event.public_description.present?), video_url: event.video_url.presence },
        site: PublicationProps.new(view: view, record: event, stats: current_user.sourcier?,
                                   publish_url: view.publish_event_path(event), unpublish_url: view.unpublish_event_path(event)).to_h,
        thread: Comments::ThreadProps.new(commentable: event, current_user: current_user, view: view).to_h
      }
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
    def image_url(event) = (view.url_for(event.image) if event.image.attached?)
  end
end
