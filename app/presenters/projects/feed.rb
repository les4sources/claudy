# frozen_string_literal: true

module Projects
  # Ce qui se passe dans un projet, du plus récent au plus ancien : messages,
  # tâches ajoutées ou faites, notes, documents, décisions, points d'étape.
  #
  # Rien n'est écrit pour le fil : il se lit dans ce que chaque geste a déjà
  # laissé (les tâches, dans leurs versions PaperTrail). Plusieurs gestes de
  # suite de la même personne sur la même chose n'en font qu'un.
  class Feed
    LIMIT = 40

    # `kind` et `subject` : ce qui se regroupe. `what` : l'objet, en gras.
    Entry = Struct.new(:at, :user_id, :kind, :subject, :what, :quote, :place, :count, keyword_init: true)

    def initialize(project:, limit: LIMIT)
      @project = project
      @limit = limit
    end

    def entries
      @entries ||= merge([*messages, *task_events, *notes, *documents, *decisions, *points].sort_by { |entry| -entry.at.to_f }.first(@limit))
    end

    private

    attr_reader :project

    def messages
      topics = project.topics.index_by(&:id)
      comments = Comment.where(commentable_type: "ProjectTopic", commentable_id: topics.keys)
      openings = comments.group(:commentable_id).minimum(:id).values.to_set
      comments.includes(:rich_text_body).order(created_at: :desc).limit(@limit).map do |comment|
        topic = topics[comment.commentable_id]
        opening = openings.include?(comment.id)
        text = comment.body.to_plain_text.squish
        Entry.new(at: comment.created_at, user_id: comment.author_id, kind: opening ? :topic : :message, subject: topic.id, what: topic.title,
                  quote: (text unless text == topic.title), place: { vue: "discussions", sujet: topic.id }, count: 1)
      end
    end

    def task_events
      tasks = project.tasks.index_by(&:id)
      versions = PaperTrail::Version.where(item_type: "Task", item_id: tasks.keys, event: %w[create update]).order(id: :desc).limit(@limit * 3)
      versions.filter_map do |version|
        closed = version.event == "update"
        next if closed && version.changeset["status"]&.last != Task::STATUS_CLOSED

        task = tasks[version.item_id]
        Entry.new(at: version.created_at, user_id: version.whodunnit.to_s[/\A\d+\z/]&.to_i, kind: closed ? :task_done : :task_added, what: task.name,
                  place: { vue: "taches", tache: task.id }, count: 1)
      end
    end

    def notes
      project.notes.order(updated_at: :desc).limit(@limit).map do |note|
        fresh = note.updated_at < note.created_at + 1.hour && note.author_id == note.editor_id
        Entry.new(at: note.updated_at, user_id: note.editor_id, kind: fresh ? :note_written : :note_edited, subject: note.id, what: note.title,
                  place: { vue: "notes", note: note.id }, count: 1)
      end
    end

    def documents
      return [] unless project.document_folder

      DocumentFile.kept.where(document_folder_id: project.document_folder.subtree_ids).order(created_at: :desc).limit(@limit).map do |file|
        Entry.new(at: file.created_at, user_id: file.uploaded_by_id, kind: :document, what: file.name, place: { vue: "documents" }, count: 1)
      end
    end

    def decisions
      project.decisions.includes(:recorded_by).order(created_at: :desc).limit(@limit).map do |decision|
        Entry.new(at: decision.created_at, user_id: decision.recorded_by&.user&.id, kind: :decision, subject: decision.id, what: decision.title,
                  place: decision.project_topic_id ? { vue: "discussions", sujet: decision.project_topic_id } : { decision: decision.id }, count: 1)
      end
    end

    def points
      project.points.latest_first.limit(@limit).map do |point|
        Entry.new(at: point.created_at, user_id: point.author_id, kind: :point, subject: point.id, quote: point.body, place: {}, count: 1)
      end
    end

    # Voisins, même personne, même geste, même jour (et même sujet).
    def merge(entries)
      entries.each_with_object([]) do |entry, merged|
        last = merged.last
        if last && [last.user_id, last.kind, last.subject, last.at.to_date] == [entry.user_id, entry.kind, entry.subject, entry.at.to_date]
          last.count += 1
        else
          merged << entry
        end
      end
    end
  end
end
