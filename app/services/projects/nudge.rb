module Projects
  # « Où on en est » : après trois semaines sans nouvelles, la cloche de ceux qui
  # portent le projet le leur demande. Jamais d'email (Michael, 2026-12-30), et
  # pas plus d'une fois toutes les trois semaines.
  class Nudge < ServiceBase
    def initialize(now: Time.current)
      @now = now
    end

    # Rend les projets rappelés.
    def run!
      Project.where(status: "active").includes(:latest_point, carriers: :user).select { |project| nudge(project) }
    end

    private

    def nudge(project)
      return false unless project.stale?(@now)
      return false if project.last_nudged_on && project.last_nudged_on > (@now - ProjectPoint::STALE_AFTER).to_date

      told = Notifications::Notify.broadcast(
        recipients: project.carrier_users, kind: "project_nudge", title: "« #{project.name} » : où on en est ?",
        body: "Personne n’a donné de nouvelles depuis #{Projects::Ago.weeks(project.last_news_at, @now)}. Une phrase suffit.",
        url: Rails.application.routes.url_helpers.project_path(project, point: 1), notifiable: project, email: false
      )
      return false if told.empty?

      project.update_columns(last_nudged_on: @now.to_date)
      true
    end
  end
end
