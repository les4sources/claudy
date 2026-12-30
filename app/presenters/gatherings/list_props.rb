# frozen_string_literal: true

module Gatherings
  # La liste des rassemblements et leur formulaire, pour les écrans React
  # (`gatherings/index`, `new`, `edit`). La fiche, elle, vient de
  # `Gatherings::PageProps`.
  class ListProps
    PER_PAGE = 40
    LABELS = { upcoming: "À venir", past: "Passés" }.freeze

    def initialize(view:)
      @view = view
    end

    # Les vrais rassemblements seulement : les absences et les congés se lisent
    # dans l'agenda (`Gathering.meetings`).
    def index(team: nil, past: false, page: nil)
      scope = Gathering.meetings
      scope = scope.for_team(team.id) if team
      lists = { upcoming: scope.upcoming, past: scope.past }
      shown = lists[past ? :past : :upcoming].includes(:gathering_category, :teams).paginate(page: page, per_page: PER_PAGE)

      {
        gatherings: shown.map { |gathering| row(gathering) },
        views: lists.map { |key, list| { label: LABELS[key], count: list.count, href: list_url(team, key == :past), current: (key == :past) == past } },
        teams: team_filter(team, past),
        past: past,
        page: shown.current_page,
        pages: shown.total_pages,
        total: shown.total_entries,
        per_page: PER_PAGE,
        urls: { index: view.gatherings_path, new: view.new_gathering_path, categories: view.gathering_categories_path }
      }
    end

    def form(gathering)
      {
        gathering: {
          name: gathering.name.to_s,
          gathering_category_id: gathering.gathering_category_id.to_s,
          location: gathering.location.to_s,
          starts_at_date: gathering.starts_at&.to_date&.iso8601.to_s,
          starts_at_time: gathering.starts_at&.strftime("%H:%M").to_s,
          ends_at_date: gathering.ends_at&.to_date&.iso8601.to_s,
          ends_at_time: gathering.ends_at&.strftime("%H:%M").to_s,
          team_ids: gathering.team_ids.map(&:to_s),
          notes_html: gathering.notes.to_s
        },
        title: (GatheringDecorator.new(gathering).display_name if gathering.persisted?),
        categories: categories(gathering).map { |category| category_choice(category) },
        teams: Team.ordered.map { |team| { value: team.id.to_s, label: team.name } },
        editor: { direct_upload_url: view.rails_direct_uploads_url, blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") },
        urls: { index: view.gatherings_path, show: (view.gathering_path(gathering) if gathering.persisted?),
                submit: gathering.persisted? ? view.gathering_path(gathering) : view.gatherings_path }
      }
    end

    private

    attr_reader :view

    def row(gathering)
      category = gathering.gathering_category
      moment = Moment.new(gathering)
      {
        id: gathering.id,
        title: gathering.name.presence || category&.name || "Rassemblement",
        url: view.gathering_path(gathering),
        category: (category_name(category) if category),
        teams: gathering.teams.map(&:name),
        moment: moment.label,
        month: month(gathering),
        status: moment.status,
        location: gathering.location.presence
      }
    end

    # L'intertitre de la liste à venir. Commencé le mois passé et toujours en
    # cours : il se range dans le mois actuel.
    def month(gathering)
      date = gathering.starts_at.to_date
      date = Date.current if gathering.ends_at.to_date >= Date.current && date < Date.current
      I18n.l(date, format: "%B %Y").capitalize
    end

    # Le type d'un rassemblement reste proposé, même supprimé depuis.
    def categories(gathering) = GatheringCategory.ordered.to_a | [gathering.gathering_category].compact

    def category_name(category) = { name: category.name, color: Palette.css(category.color) }

    # Les horaires habituels du type préremplissent le formulaire.
    def category_choice(category)
      { value: category.id.to_s, label: category.name, color: Palette.css(category.color),
        starts_at: category.default_start_time&.strftime("%H:%M"), minutes: category.default_duration_minutes }
    end

    def team_filter(team, past)
      teams = Team.ordered.to_a
      return [] if teams.empty?

      [nil, *teams].map { |choice| { label: choice&.name || "Tous les pôles", href: list_url(choice, past), current: choice == team } }
    end

    def list_url(team, past) = view.gatherings_path({ team_id: team&.id, vue: ("passes" if past) }.compact)
  end
end
