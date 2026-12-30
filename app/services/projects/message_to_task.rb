module Projects
  # Un message d'une discussion devient une tâche : son texte en est le nom,
  # raccourci au besoin, le message entier la description.
  class MessageToTask < ServiceBase
    NAME_LIMIT = 90

    attr_reader :task

    def initialize(comment:, project:)
      @comment = comment
      @project = project
    end

    def run = catch_error { run! }

    def run!
      text = @comment.body.to_plain_text.squish
      name = text.truncate(NAME_LIMIT, separator: " ", omission: "…")
      raise ServiceError, "Ce message n’a pas de texte : écris la tâche en bas de la page." if name.blank?

      @task = @project.default_bundle.tasks.build(project: @project, name: name)
      task.description = @comment.body.body.to_html if name != text
      task.save!
      true
    end
  end
end
