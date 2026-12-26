# frozen_string_literal: true

module Projects
  # Les projets et leurs actions pour les écrans React (`projects/*`, `tasks/*`).
  # Ce qui se compte vient de `Projects::Home` et `Projects::Sheet`.
  class PageProps
    TASK_STATUS = {
      Task::STATUS_CLOSED => { kind: :ok, label: "Faite" },
      Task::STATUS_CANCELED => { kind: :off, label: "Annulée" },
      Task::STATUS_IN_PROGRESS => { kind: :pre, label: "En cours" }
    }.freeze
    TASK_STATUS_OPTIONS = [
      [Task::STATUS_OPEN, "À faire"], [Task::STATUS_IN_PROGRESS, "En cours"], [Task::STATUS_CLOSED, "Faite"], [Task::STATUS_CANCELED, "Annulée"]
    ].map { |value, label| { value: value, label: label } }.freeze
    SIBLINGS_LIMIT = 8

    def initialize(view:, current_user:, today: Date.current)
      @view = view
      @current_user = current_user
      @today = today
    end

    def index(home)
      {
        phrase: home.phrase.join,
        done_view: home.done_view?,
        ongoing_count: home.ongoing_count,
        done_count: home.done_count,
        groups: home.groups.map do |team, cards|
          { id: team&.id, name: team&.name, url: team && team_url(team), projects: cards.map { |card| project_card(card) } }
        end,
        my_tasks: home.my_tasks.map { |task| task_row(task).merge(project: task.project&.name) },
        urls: { index: view.projects_path, done: view.projects_path(vue: "done"), new: view.new_project_path }
      }
    end

    def show(sheet)
      project = sheet.project
      {
        project: {
          id: project.id,
          name: project.name,
          status: project_status(project),
          due: due(project.due_date, late: sheet.project_late?),
          carrier: (AvatarProps.for(project.human) if project.human),
          team: (team_link(project.team) if project.team),
          description_html: rich(project.description)
        },
        lists: sheet.lists.map { |list| task_list(list) },
        total_count: sheet.total_count,
        done_count: sheet.done_count,
        overdue_count: sheet.overdue_tasks.size,
        upcoming: sheet.upcoming.map { |task| task_row(task) },
        team_members: sheet.people.map do |person|
          { person: AvatarProps.for(person.human), url: view.human_path(person.human), carrier: person.carrier, open_count: person.open_count }
        end,
        people: people,
        thread: thread(project),
        urls: { index: view.projects_path, show: view.project_path(project), edit: view.edit_project_path(project),
                tasks: view.tasks_path, bundles: view.bundles_path }
      }
    end

    def form(project)
      {
        project: {
          name: project.name.to_s,
          team_id: project.team_id.to_s,
          human_id: project.human_id.to_s,
          status: project.status,
          due_date: project.due_date&.iso8601.to_s,
          description_html: project.description.to_s
        },
        teams: Team.ordered.map { |team| { value: team.id.to_s, label: team.name } },
        people: people,
        statuses: Project::STATUS_LABELS.map { |value, label| { value: value, label: label } },
        editor: editor,
        urls: { index: view.projects_path, show: (view.project_path(project) if project.persisted?),
                submit: project.persisted? ? view.project_path(project) : view.projects_path }
      }
    end

    def task(task)
      {
        task: {
          id: task.id,
          name: task.name,
          done: task.closed?,
          open: TaskStats.open?(task),
          status: TASK_STATUS.fetch(task.status, { kind: :wait, label: "À faire" }),
          due: (view.l(task.due_date, format: "%A %-d %B %Y") if task.due_date),
          late: late?(task),
          humans: task.humans.map { |human| { person: AvatarProps.for(human), url: view.human_path(human) } },
          description_html: rich(task.description)
        },
        project: (named_link(task.project, view.project_path(task.project)) if task.project),
        bundle: task.bundle&.name,
        siblings: siblings(task).map { |other| task_row(other) },
        thread: thread(task),
        urls: { projects: view.projects_path, show: view.task_path(task), edit: view.edit_task_path(task) }
      }
    end

    def task_form(task)
      {
        task: {
          name: task.name.to_s,
          human_ids: task.human_ids,
          due_date: task.due_date&.iso8601.to_s,
          status: task.status || Task::STATUS_OPEN,
          description_html: task.description.to_s
        },
        project: (named_link(task.project, view.project_path(task.project)) if task.project),
        people: people,
        statuses: TASK_STATUS_OPTIONS,
        editor: editor,
        urls: { projects: view.projects_path, show: view.task_path(task) }
      }
    end

    private

    attr_reader :view, :current_user, :today

    def project_card(card)
      project = card.project
      {
        id: project.id,
        url: view.project_path(project),
        name: project.name,
        status: (project_status(project) unless project.status == "active"),
        paused: card.paused?,
        excerpt: view.truncate(project.description&.to_plain_text.to_s.squish, length: 120, separator: " ", escape: false).presence,
        done_count: card.done_count,
        total_count: card.total_count,
        overdue_count: card.overdue_count,
        people: card.people.map { |human| AvatarProps.for(human) },
        due: due(project.due_date, late: card.late?)
      }
    end

    def task_list(list)
      bundle = list.bundle
      { id: bundle.id, name: bundle.name, url: view.bundle_path(bundle),
        open_tasks: list.open_tasks.map { |task| todo(task) }, done_tasks: list.done_tasks.map { |task| todo(task) } }
    end

    def todo(task)
      task_row(task).merge(done: task.closed?, in_progress: task.status == Task::STATUS_IN_PROGRESS,
                           humans: task.humans.map { |human| AvatarProps.for(human) }, edit_url: view.edit_task_path(task))
    end

    def task_row(task) = { id: task.id, name: task.name, url: view.task_path(task), due: due(task.due_date, late: late?(task)) }

    def late?(task) = task.due_date.present? && task.due_date < today && TaskStats.open?(task)

    # « 10 janvier », avec l'année quand ce n'est pas celle-ci.
    def due(date, late:)
      { label: view.l(date, format: date.year == today.year ? "%-d %B" : "%-d %B %Y"), late: late } if date
    end

    def siblings(task)
      return [] if task.bundle.nil?

      task.bundle.tasks.where.not(id: task.id)
          .where("tasks.status IS NULL OR tasks.status NOT IN (?)", [Task::STATUS_CLOSED, Task::STATUS_CANCELED])
          .order(Arel.sql("tasks.due_date IS NULL, tasks.due_date, tasks.id")).limit(SIBLINGS_LIMIT)
    end

    def project_status(project)
      { kind: { "done" => :ok, "paused" => :off }.fetch(project.status, :pre), label: project.status_label }
    end

    def people = Human.order(:name).map { |human| AvatarProps.for(human).merge(id: human.id) }

    def team_url(team) = view.team_path(team, anchor: "projets")
    def team_link(team) = named_link(team, team_url(team))
    def named_link(record, url) = { name: record.name, url: url }
    def rich(text) = (text.to_s if text&.body.present?)
    def thread(record) = Comments::ThreadProps.new(commentable: record, current_user: current_user, view: view).to_h

    def editor
      { direct_upload_url: view.rails_direct_uploads_url, blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") }
    end
  end
end
