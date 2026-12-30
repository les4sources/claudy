module Teams
  # La page du pôle (Organisation › Pôles) : ses comptes, ses projets, qui en
  # est, ses rassemblements et ce qu'il y décide.
  class PageProps
    GATHERINGS_LIMIT = 5
    DECISIONS_LIMIT = 10

    def initialize(view:, team:, today: Date.current)
      @view = view
      @team = team
      @today = today
    end

    def show(year:)
      {
        team: identity,
        accounts: AccountsProps.new(view: view, accounts: Accounts.new(team: team, year: year, today: today)).to_h,
        projects: projects,
        members: members,
        gatherings: { upcoming: upcoming.map { |gathering| meeting(gathering) }, past: past.map { |gathering| meeting(gathering) } },
        decisions: decisions.map { |decision| decided(decision) },
        urls: { index: view.organisation_teams_path, edit: view.edit_team_path(team), new_project: view.new_project_path(team_id: team.id) }
      }
    end

    private

    attr_reader :view, :team, :today

    def identity
      {
        name: team.name, kind: team.kind_label, analytic_code: team.analytic_code.presence,
        parent: (link(team.parent, view.team_path(team.parent)) if team.parent),
        children: team.children.ordered.map { |child| link(child, view.team_path(child)) },
        description_html: (team.description.to_s if team.description&.body.present?)
      }
    end

    # Les référent·e·s d'abord.
    def members
      team.active_memberships.includes(:human).sort_by { |membership| [membership.role == "referent" ? 0 : 1, membership.human.name.to_s] }
          .map do |membership|
        { id: membership.id, person: AvatarProps.for(membership.human), url: view.human_path(membership.human), referent: membership.role == "referent" }
      end
    end

    def projects
      board = ProjectBoard.new(team: team, today: today)
      {
        summary: Project::STATUSES.filter_map { |status| "#{board.counts[status]} #{Project::STATUS_LABELS[status].downcase}" if board.counts[status].to_i.positive? }.join(", "),
        shared: board.sub_teams?,
        ongoing: board.ongoing.map { |row| ongoing(row) },
        finished: board.finished.map { |row| counts(row) },
        upcoming: board.upcoming_tasks.map do |task|
          { id: task.id, name: task.name, url: view.task_path(task), project: task.project.name,
            due: due(task.due_date, late: task.due_date.present? && task.due_date < today) }
        end
      }
    end

    def counts(row)
      { id: row.project.id, **link(row.project, view.project_path(row.project)), done_count: row.done_count, total_count: row.total_count }
    end

    def ongoing(row)
      project = row.project
      counts(row).merge(
        paused: project.status == "paused",
        overdue_count: row.overdue_count,
        carriers: project.carriers.map { |human| AvatarProps.for(human) },
        team: (project.team.name if project.team_id != team.id),
        due: due(project.due_date, late: row.late?)
      )
    end

    def upcoming = @upcoming ||= team.gatherings.upcoming.includes(:gathering_category).limit(GATHERINGS_LIMIT).to_a

    def past
      @past ||= team.gatherings.where("ends_at < ?", Time.current).includes(:gathering_category)
                    .order(starts_at: :desc).limit(GATHERINGS_LIMIT).to_a
    end

    # Celles prises lors des rassemblements listés.
    def decisions
      Decision.where(gathering_id: (upcoming + past).map(&:id)).includes(:gathering).recent.limit(DECISIONS_LIMIT)
    end

    def meeting(gathering)
      { id: gathering.id, name: GatheringDecorator.new(gathering).display_name, url: view.gathering_path(gathering), moment: Gatherings::Moment.new(gathering).label }
    end

    def decided(decision)
      gathering = decision.gathering
      { id: decision.id, title: decision.title, url: view.decision_path(decision), date: decision.taken_at && I18n.l(decision.taken_at.to_date, format: "%-d %B %Y"),
        gathering: (GatheringDecorator.new(gathering).display_name if gathering) }
    end

    # « 10 janvier », avec l'année quand ce n'est pas celle-ci.
    def due(date, late:)
      { label: view.l(date, format: date.year == today.year ? "%-d %B" : "%-d %B %Y"), late: late } if date
    end

    def link(record, url) = { name: record.name, url: url }
  end
end
