module Projects
  # Lancer une discussion : un sujet et son premier message. Sans message, le
  # sujet en tient lieu : personne n'est prévenu d'une discussion vide.
  class StartTopic < ServiceBase
    attr_reader :topic

    def initialize(project:, author:)
      @topic = project.topics.build(author: author)
      @author = author
    end

    def run(params) = catch_error { run!(params) }

    def run!(params)
      topic.title = params[:title]
      topic.task = topic.project.tasks.find_by(id: params[:task_id]) if params[:task_id].present?
      comment = nil
      ProjectTopic.transaction do
        topic.save!
        body = params[:body].presence || ERB::Util.html_escape(topic.title)
        comment = topic.comments.create!(author: @author, body: body)
      end
      Notifications::CommentPosted.call(comment)
      true
    end
  end
end
