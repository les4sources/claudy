# frozen_string_literal: true

module Projects
  # Les formulaires complets : un projet, une tâche.
  class FormProps < BaseProps
    TASK_STATUSES = [
      [Task::STATUS_OPEN, "À faire"], [Task::STATUS_IN_PROGRESS, "En cours"], [Task::STATUS_CLOSED, "Faite"], [Task::STATUS_CANCELED, "Annulée"]
    ].map { |value, label| { value: value, label: label } }.freeze

    def initialize(view:, now: Time.current)
      @view = view
      @now = now
    end

    def project(project, carrier_ids:)
      {
        project: {
          name: project.name.to_s, team_id: project.team_id.to_s, carrier_ids: carrier_ids,
          status: project.status, due_date: project.due_date&.iso8601.to_s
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
      project = task.project
      {
        task: {
          name: task.name.to_s, human_ids: task.human_ids, bundle_id: task.bundle_id.to_s, due_date: task.due_date&.iso8601.to_s,
          status: task.status || Task::STATUS_OPEN, description_html: task.description.to_s
        },
        project: (link(project, view.project_path(project, vue: "taches")) if project),
        bundles: (project&.bundles || []).map { |bundle| { value: bundle.id.to_s, label: bundle.name } },
        people: people,
        statuses: TASK_STATUSES,
        editor: editor,
        urls: { projects: view.projects_path, submit: view.task_path(task),
                back: project ? view.project_path(project, vue: "taches", tache: task.id) : view.projects_path }
      }
    end
  end
end
