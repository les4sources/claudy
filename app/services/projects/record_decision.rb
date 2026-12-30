module Projects
  # « Noter ce qu'on décide » dans une discussion : la décision va au registre du
  # collectif, liée au projet et à la discussion.
  class RecordDecision < ServiceBase
    TITLE_LIMIT = 120

    attr_reader :decision

    def initialize(topic:, human:)
      @topic = topic
      @human = human
    end

    def run(text) = catch_error { run!(text) }

    def run!(text)
      text = text.to_s.squish
      raise ServiceError, "Écris ce que vous avez décidé." if text.blank?

      @decision = Decision.create!(title: text.truncate(TITLE_LIMIT, separator: " ", omission: "…"), summary: text,
                                   taken_at: Date.current, recorded_by: @human, project: @topic.project, project_topic: @topic)
      true
    end
  end
end
