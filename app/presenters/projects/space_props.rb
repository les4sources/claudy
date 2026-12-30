# frozen_string_literal: true

module Projects
  # La page d'un projet (Michael, 2026-12-30) : une seule colonne, cinq onglets.
  # Chaque onglet est une adresse (`?vue=`) ; on n'envoie que le contenu de celui
  # qu'on regarde, et les comptes des autres.
  class SpaceProps < BaseProps
    VIEWS = { "taches" => :tasks, "discussions" => :topics, "notes" => :notes, "documents" => :documents }.freeze
    DECISIONS_LIMIT = 8
    FILTERS = { "libres" => "free", "toi" => "mine", "faites" => "done" }.freeze

    # `place` : les paramètres de l'adresse (`vue`, `tache`, `sujet`, `note`, …).
    def initialize(view:, project:, user:, visit:, place: {}, now: Time.current)
      @view = view
      @project = project
      @user = user
      @visit = visit
      @place = place
      @now = now
    end

    def to_h
      shown = content
      {
        project: identity, point: point, pointing: @place[:point].present?,
        view: current, tabs: tabs,
        **shown,
        bundles: bundles.map { |bundle| { value: bundle.id.to_s, label: bundle.name } },
        draft: draft,
        urls: {
          index: view.projects_path, show: here, edit: view.edit_project_path(project), carrier: view.project_carrier_path(project),
          points: view.project_points_path(project), topics: view.project_topics_path(project), notes: view.project_notes_path(project),
          documents: view.project_documents_path(project), tasks: view.tasks_path, bundles: view.bundles_path,
          free_tasks: here(vue: "taches", filtre: "libres"), topic_list: here(vue: "discussions"), note_list: here(vue: "notes")
        }
      }
    end

    private

    attr_reader :project, :visit

    def current = @current ||= VIEWS.fetch(@place[:vue], :now)
    def here(**place) = view.project_path(project, **place)

    def content
      case current
      when :now then { now: essentials, groups: groups }
      when :tasks then { groups: groups, filter: FILTERS.fetch(@place[:filtre], "open"), open_task: @place[:tache].to_i.nonzero? }
      when :topics then { topics: topics.map { |topic| topic_row(topic) }, topic: opened_topic }
      when :notes then { notes: notes.map { |note| note_row(note) }, note: opened_note }
      when :documents then { documents: documents, folder: folder_link }
      end
    end

    # --- L'en-tête ---------------------------------------------------------------

    def identity
      {
        id: project.id, name: project.name,
        status: ({ kind: project.done? ? :ok : :off, label: project.status_label } unless project.status == "active"),
        team: (link(project.team, view.team_path(project.team, anchor: "projets")) if project.team),
        due: due(project.due_date, late: project.due_date.present? && project.due_date < today && !project.done?),
        carriers: project.carriers.map { |human| person(human).merge(me: human.id == me_id) }
      }
    end

    def point
      last = project.latest_point
      return { body: nil, stale: project.stale?(now) && "Pas de nouvelles depuis #{Ago.weeks(project.created_at, now)}." } if last.nil?

      { body: last.body, author: author(last.author), at: ago(last.created_at),
        stale: project.stale?(now) && "Pas de nouvelles depuis #{Ago.weeks(last.created_at, now)}." }
    end

    # Le compte est le total ; le point jaune dit qu'il y a du nouveau.
    def tabs
      open = TaskStats.open_tasks([project.id]).count
      [
        { key: :now, label: "L’essentiel", href: here },
        { key: :tasks, label: "Tâches", href: here(vue: "taches"), count: open },
        { key: :topics, label: "Discussions", href: here(vue: "discussions"), count: topics.size, fresh: topics.any? { |topic| unread(topic).positive? } },
        { key: :notes, label: "Notes", href: here(vue: "notes"), count: notes.size, fresh: notes.any? { |note| fresh_note?(note) } },
        { key: :documents, label: "Documents", href: here(vue: "documents"), count: files.count }
      ].map { |tab| tab.merge(current: tab[:key] == current) }
    end

    # Ce que la barre d'ajout propose d'entrée : discuter d'une tâche qui n'a pas
    # encore sa discussion.
    def draft
      task = project.tasks.find_by(id: @place[:parler]) if @place[:parler]
      { task_id: task.id, title: task.name } if task && task.topic.nil?
    end

    # --- L'essentiel -------------------------------------------------------------

    def essentials
      since = visit.previous_seen_at
      news, earlier = feed.partition { |entry| since && entry.at > since && entry.user_id != @user.id }
      {
        last_visit: (Ago.visit(since, now) if since),
        news: news.map { |entry| feed_row(entry) },
        earlier: earlier.map { |entry| feed_row(entry) },
        decisions: project.decisions.recent.limit(DECISIONS_LIMIT).map do |decision|
          { id: decision.id, title: decision.title, url: view.decision_path(decision), at: Ago.day(decision.taken_at, today) }
        end,
        empty: feed.empty? && project.tasks.none? && topics.empty? && notes.empty?
      }
    end

    def feed = @feed ||= Feed.new(project: project).entries

    def feed_row(entry)
      count = entry.count
      verb, what = case entry.kind
                   when :topic then ["a lancé", entry.what]
                   when :message then [count > 1 ? "a écrit #{count} messages dans" : "a répondu dans", entry.what]
                   when :task_added then count > 1 ? ["a ajouté", "#{count} tâches"] : ["a ajouté la tâche", entry.what]
                   when :task_done then count > 1 ? ["a terminé", "#{count} tâches"] : ["a terminé", entry.what]
                   when :note_written then ["a écrit la note", entry.what]
                   when :note_edited then ["a modifié la note", entry.what]
                   when :document then count > 1 ? ["a déposé", "#{count} documents"] : ["a déposé", entry.what]
                   when :decision then ["a noté une décision :", entry.what]
                   when :point then ["a fait le point", nil]
                   end
      { who: author(users[entry.user_id]), verb: verb, what: what, at: ago(entry.at),
        quote: view.truncate(entry.quote.to_s, length: 160, separator: " ", escape: false).presence, url: feed_url(entry) }
    end

    def feed_url(entry)
      return view.decision_path(entry.place[:decision]) if entry.place[:decision]
      return if entry.place.empty?

      here(**(entry.count > 1 ? entry.place.except(:tache) : entry.place))
    end

    def users = @users ||= User.includes(:human).where(id: feed.map(&:user_id).compact.uniq).index_by(&:id)

    # --- Les tâches --------------------------------------------------------------

    def bundles = @bundles ||= project.bundles.order(Arel.sql("bundles.position IS NULL, bundles.position, bundles.id")).to_a

    # Toutes les tâches, faites comprises, par groupe : l'écran filtre. Les
    # annulées ne s'affichent pas.
    def groups
      tasks = Task.where(bundle_id: bundles.map(&:id)).where("tasks.status IS DISTINCT FROM ?", Task::STATUS_CANCELED)
                  .includes(:humans, :rich_text_description, :topic).group_by(&:bundle_id)
      messages = Comment.where(commentable_type: "ProjectTopic").group(:commentable_id).count if tasks.values.flatten.any?(&:topic)
      bundles.map do |bundle|
        { id: bundle.id, name: bundle.name, url: view.bundle_path(bundle),
          tasks: sort(tasks.fetch(bundle.id, [])).map { |task| task_row(task, messages.to_h) } }
      end
    end

    # À faire d'abord, la date la plus proche en tête ; puis les faites, la
    # dernière cochée en tête.
    def sort(tasks)
      open, done = tasks.partition { |task| TaskStats.open?(task) }
      open.sort_by { |task| [task.due_date || Date.new(9999), task.id] } + done.sort_by { |task| -task.updated_at.to_i }
    end

    def task_row(task, messages)
      {
        id: task.id, name: task.name, done: task.closed?, in_progress: task.status == Task::STATUS_IN_PROGRESS,
        due: due(task.due_date, late: late?(task)), sort_date: task.due_date&.iso8601,
        humans: task.humans.map { |human| person(human).merge(me: human.id == me_id) }, mine: task.humans.any? { |human| human.id == me_id },
        description_html: rich(task.description),
        url: view.task_path(task), edit_url: view.edit_task_path(task), take_url: view.take_task_path(task),
        talk_url: task.topic ? here(vue: "discussions", sujet: task.topic.id) : here(vue: "discussions", parler: task.id),
        messages_count: task.topic ? messages[task.topic.id].to_i : 0
      }
    end

    # --- Les discussions ---------------------------------------------------------

    # La dernière où l'on a écrit en tête.
    def topics
      @topics ||= project.topics.includes(:decisions).to_a.sort_by { |topic| -(last_message(topic)&.created_at || topic.created_at).to_f }
    end

    # Les messages de toutes les discussions, sans leur texte.
    def messages
      @messages ||= Comment.where(commentable_type: "ProjectTopic", commentable_id: project.topics.select(:id))
                           .select(:id, :commentable_id, :author_id, :created_at).order(:created_at).group_by(&:commentable_id)
    end

    def last_message(topic) = messages[topic.id]&.last

    def unread(topic)
      since = visit.read_until(topic)
      messages.fetch(topic.id, []).count { |message| message.author_id != @user.id && message.created_at > since }
    end

    def topic_row(topic)
      last = last_texts[last_message(topic)&.id]
      {
        id: topic.id, title: topic.title, url: here(vue: "discussions", sujet: topic.id),
        who: author(last&.author || topic.author), excerpt: view.truncate(last&.body&.to_plain_text.to_s.squish, length: 140, separator: " ", escape: false).presence,
        at: ago(last&.created_at || topic.created_at), unread: unread(topic), decided: topic.decisions.any?
      }
    end

    def last_texts
      @last_texts ||= Comment.where(id: topics.filter_map { |topic| last_message(topic)&.id }).includes(:rich_text_body, author: :human).index_by(&:id)
    end

    # Celle de l'adresse ; seule de son espèce, elle s'ouvre d'office.
    def opened_topic
      return if @place[:parler] && draft

      topic = topics.find { |one| one.id == @place[:sujet].to_i } || (topics.first if topics.one?)
      return if topic.nil?

      visit.read!(topic, now: now)
      {
        id: topic.id, title: topic.title, url: view.project_topic_path(project, topic),
        thread: Comments::ThreadProps.new(commentable: topic, current_user: @user, view: view).to_h,
        decisions: topic.decisions.sort_by(&:id).map { |decision| { id: decision.id, text: decision.summary, url: view.decision_path(decision) } },
        task: (link(topic.task, view.task_path(topic.task)) if topic.task),
        agenda: agenda(topic),
        next_gathering: (next_gathering_label if topic.agenda_item.nil?),
        task_url: view.task_project_topic_path(project, topic),
        decision_url: view.decision_project_topic_path(project, topic),
        agenda_url: view.agenda_project_topic_path(project, topic)
      }
    end

    def agenda(topic)
      gathering = topic.agenda_item&.gathering
      { name: moment(gathering), url: view.gathering_path(gathering) } if gathering
    end

    def next_gathering_label
      gathering = PutOnAgenda.next_gathering(project)
      "#{GatheringDecorator.new(gathering).display_name}, #{moment(gathering)}" if gathering
    end

    def moment(gathering) = Gatherings::Moment.new(gathering, now: now).label.downcase_first

    # --- Les notes ---------------------------------------------------------------

    def notes = @notes ||= project.notes.with_rich_text_body.includes(editor: :human).order(updated_at: :desc, id: :desc).to_a

    def fresh_note?(note) = note.editor_id != @user.id && note.updated_at > visit.read_until(note)

    def note_row(note)
      { id: note.id, title: note.title, url: here(vue: "notes", note: note.id), who: author(note.editor), at: ago(note.updated_at), fresh: fresh_note?(note),
        excerpt: view.truncate(note.body.to_plain_text.squish, length: 140, separator: " ", escape: false).presence }
    end

    def opened_note
      note = notes.find { |one| one.id == @place[:note].to_i } || (notes.first if notes.one?)
      return if note.nil?

      visit.read!(note, now: now)
      former = note.former_versions
      writers = User.includes(:human).where(id: former.map(&:user_id)).index_by(&:id)
      {
        id: note.id, title: note.title, html: rich(note.body), editable_html: note.body.to_s, writing: @place[:ecrire].present?,
        who: author(note.editor), at: ago(note.updated_at),
        former: former.map do |version|
          { id: version.id, title: version.title, who: author(writers[version.user_id]), at: ago(version.at),
            html: ActionText::Content.new(version.html).to_rendered_html_with_layout }
        end,
        url: view.project_note_path(project, note), restore_url: view.restore_project_note_path(project, note),
        editor: editor
      }
    end

    # --- Les documents -----------------------------------------------------------

    def folder = @folder ||= (project.document_folder unless project.document_folder&.trashed?)

    def files
      @files ||= folder ? DocumentFile.kept.where(document_folder_id: folder.subtree_ids) : DocumentFile.none
    end

    def documents
      files.includes(uploaded_by: :human).with_attached_file.order(created_at: :desc).map do |file|
        { id: file.id, name: file.name, url: view.documents_file_path(file), kind: file.kind_label, who: author(file.uploaded_by), at: ago(file.created_at) }
      end
    end

    def folder_link = ({ name: folder.path_label, url: view.documents_folder_path(folder) } if folder)
  end
end
