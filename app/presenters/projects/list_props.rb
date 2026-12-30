# frozen_string_literal: true

module Projects
  # La page Projets (Michael, 2026-12-30) : d'abord ceux qu'on porte, puis ceux
  # des autres. Chacun tient en une ligne : où on en est, depuis quand, et s'il
  # cherche des bras.
  class ListProps < BaseProps
    def initialize(view:, user:, now: Time.current)
      @view = view
      @user = user
      @now = now
    end

    def to_h
      active, others = projects.partition { |project| project.status == "active" }
      mine, rest = active.partition { |project| project.carriers.any? { |human| human.id == me_id } }
      paused, done = others.partition { |project| project.status == "paused" }
      {
        mine: rows(mine),
        others: rows(rest),
        paused: rows(paused),
        done: done.sort_by { |project| -project.updated_at.to_i }.map { |project| row(project) },
        new_url: view.new_project_path
      }
    end

    private

    def projects = @projects ||= Project.includes(:carriers, :team, latest_point: { author: :human }).to_a

    # Ce qui a bougé le plus récemment en tête.
    def rows(list) = list.sort_by { |project| [-project.last_news_at.to_i, project.name] }.map { |project| row(project) }

    def row(project)
      point = project.latest_point
      stale = project.stale?(now)
      {
        id: project.id, name: project.name, url: view.project_path(project), team: project.team&.name,
        point: point&.body,
        news: news(project, point, stale), stale: stale,
        free_count: free_counts[project.id].to_i,
        due: due(project.due_date, late: project.due_date.present? && project.due_date < today && !project.done?),
        carriers: project.carriers.map { |human| person(human) }
      }
    end

    def news(project, point, stale)
      return "Sans nouvelles depuis #{Ago.weeks(project.last_news_at, now)}" if stale
      return "Point fait #{ago(point.created_at)}" if point

      "Créé #{ago(project.created_at)}"
    end

    # Les tâches ouvertes que personne n'a prises, par projet.
    def free_counts
      @free_counts ||= TaskStats.open_tasks(projects.map(&:id)).where.missing(:humans).group(:project_id).count
    end
  end
end
