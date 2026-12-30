# frozen_string_literal: true

module Decisions
  # Le registre des décisions pour les écrans React (`decisions/*`).
  class PageProps
    # Les rassemblements proposés à qui rattache une décision : les derniers.
    GATHERINGS_LIMIT = 100
    PER_PAGE = 30

    def initialize(view:, current_user:)
      @view = view
      @current_user = current_user
    end

    def index(query:, page: nil)
      found = Decision.search(query).recent.includes(:recorded_by, :rich_text_body, :project, gathering: :gathering_category)
                      .paginate(page: page, per_page: PER_PAGE)
      {
        query: query,
        decisions: found.map { |decision| row(decision) },
        page: found.current_page,
        pages: found.total_pages,
        total: found.total_entries,
        per_page: PER_PAGE,
        urls: { cycles: view.organisation_path, index: view.organisation_decisions_path, new: view.new_decision_path }
      }
    end

    def show(decision)
      {
        decision: row(decision).merge(
          body_html: (decision.body.to_s if decision.body.present?),
          agenda_item: decision.agenda_item&.title
        ),
        thread: Comments::ThreadProps.new(commentable: decision, current_user: current_user, view: view).to_h,
        urls: { cycles: view.organisation_path, index: view.organisation_decisions_path, edit: view.edit_decision_path(decision), show: view.decision_path(decision) }
      }
    end

    # `gathering` : celui choisi dans la liste, dont on propose les points d'ODJ.
    def form(decision, gathering: decision.gathering)
      {
        decision: {
          title: decision.title.to_s,
          summary: decision.summary.to_s,
          taken_at: decision.taken_at&.iso8601.to_s,
          body_html: decision.body.to_s,
          gathering_id: decision.gathering_id.to_s,
          agenda_item_id: decision.agenda_item_id.to_s
        },
        gatherings: gathering_choices(gathering).map { |choice| { value: choice.id.to_s, label: gathering_label(choice) } },
        agenda_items: gathering ? gathering.agenda_items.map { |item| { value: item.id.to_s, label: item.title } } : [],
        editor: { direct_upload_url: view.rails_direct_uploads_url, blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") },
        urls: { cycles: view.organisation_path, index: view.organisation_decisions_path, show: (view.decision_path(decision) if decision.persisted?),
                submit: decision.persisted? ? view.decision_path(decision) : view.decisions_path }
      }
    end

    private

    attr_reader :view, :current_user

    def row(decision)
      {
        id: decision.id,
        title: decision.title,
        summary: decision.summary,
        url: view.decision_path(decision),
        taken_at: view.l(decision.taken_at, format: "%-d %B %Y"),
        recorded_by: (AvatarProps.for(decision.recorded_by) if decision.recorded_by),
        gathering: ({ name: gathering_label(decision.gathering), url: view.gathering_path(decision.gathering) } if decision.gathering),
        project: ({ name: decision.project.name, url: view.project_path(decision.project) } if decision.project),
        excerpt: view.truncate(decision.body&.to_plain_text.to_s.squish, length: 200, separator: " ", escape: false).presence
      }
    end

    # Le rassemblement déjà choisi reste dans la liste, même ancien.
    def gathering_choices(chosen)
      recent = Gathering.meetings.includes(:gathering_category).order(starts_at: :desc).limit(GATHERINGS_LIMIT).to_a
      chosen && recent.exclude?(chosen) ? [chosen, *recent] : recent
    end

    def gathering_label(gathering)
      "#{gathering.gathering_category&.name || 'Rassemblement'} du #{view.l(gathering.starts_at.to_date, format: '%-d %B %Y')}"
    end
  end
end
