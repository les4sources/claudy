# Les données de la page d'un rassemblement, écran React (Michael 2026-12-17,
# maquette https://claude.ai/artifact/YXjvbMfgW2v4jNQB4Lu58d). Page :
# app/frontend/pages/gatherings/show.tsx.
#
# Tout ce que la page affiche est calculé ici, libellés et dates compris : la
# page React ne formate rien. Les sections suivent les options du type de
# rassemblement (`Gathering#shows?`) : une option coupée et vide disparaît.
module Gatherings
  class PageProps
    # Ce que chaque temps de l'ordre du jour attend du collectif : une ligne
    # sous le titre du temps, pour que chacun sache où il est.
    LIST_HINTS = {
      "atelier" => "On construit ensemble",
      "informations" => "On partage, on ne débat pas",
      "triage" => "On décide qui s'en occupe et quand",
      "decisions" => "On tranche ensemble"
    }.freeze

    AVATAR_TONES = %w[o g b y sand].freeze

    def initialize(gathering:, view:, current_user:, now: Time.current)
      @gathering = gathering
      @decorated = GatheringDecorator.new(gathering)
      @view = view
      @current_user = current_user
      @now = now
    end

    def to_h
      {
        gathering: gathering_props,
        options: options,
        lists: options[:agenda] ? lists : [],
        postponed_notes: options[:agenda] ? postponed_notes : [],
        future_gatherings: future_gatherings,
        actions: options[:actions] ? actions : [],
        decisions: options[:decisions] ? decisions : [],
        notes_html: rich_html(gathering.notes),
        report_html: rich_html(gathering.report),
        comments: comments,
        people: people,
        action_people: action_people,
        editor: {
          direct_upload_url: view.rails_direct_uploads_url,
          blob_url_template: view.rails_service_blob_url(":signed_id", ":filename")
        },
        urls: urls
      }
    end

    private

    attr_reader :gathering, :decorated, :view, :current_user, :now

    def h = view

    def options
      @options ||= {
        agenda: gathering.shows?(:agenda),
        decisions: gathering.shows?(:decisions),
        actions: gathering.shows?(:actions),
        notes: gathering.shows?(:notes),
        report: gathering.shows?(:report)
      }
    end

    def gathering_props
      category = gathering.gathering_category
      {
        id: gathering.id,
        title: decorated.display_name,
        category: category&.name,
        status: status,
        when: when_label,
        day_line: day_line,
        time_line: time_line,
        # Pour la bande du temps du mode réunion (heure du navigateur).
        starts_at: gathering.starts_at.iso8601,
        ends_at: gathering.ends_at.iso8601,
        location: gathering.location.presence,
        teams: gathering.teams.map(&:name),
        next_of_category: next_of_category
      }
    end

    # À venir / En cours / Terminé : la forme et le mot du design system.
    def status
      if now < gathering.starts_at
        { kind: "wait", label: "À venir" }
      elsif now <= gathering.ends_at
        { kind: "pre", label: "En cours" }
      else
        { kind: "ok", label: "Terminé" }
      end
    end

    # « Ce jeudi de 9 h à 12 h », « Jeudi 17 décembre de 9 h à 12 h »,
    # « Du 3 au 5 mars ».
    def when_label
      starts = gathering.starts_at
      unless decorated.single_day?
        return "Du #{h.l(starts.to_date, format: '%-d %B')} au #{h.l(gathering.ends_at.to_date, format: '%-d %B')}"
      end

      day = if starts.to_date == now.to_date
              "Ce #{h.l(starts.to_date, format: '%A')}"
            elsif starts.to_date == now.to_date + 1
              "Demain"
            else
              h.l(starts.to_date, format: "%A %-d %B").upcase_first
            end
      "#{day} de #{hour(starts)} à #{hour(gathering.ends_at)}"
    end

    def day_line
      if decorated.single_day?
        h.l(gathering.starts_at.to_date, format: "%A %-d %B %Y")
      else
        "du #{h.l(gathering.starts_at.to_date, format: '%-d %B')} au #{h.l(gathering.ends_at.to_date, format: '%-d %B %Y')}"
      end
    end

    def time_line = "#{hour(gathering.starts_at)} → #{hour(gathering.ends_at)}"

    # « 9 h », « 9 h 30 ».
    def hour(time)
      time.min.zero? ? "#{time.hour} h" : "#{time.hour} h #{time.strftime('%M')}"
    end

    def next_of_category
      upcoming = future_scope.first
      return nil unless upcoming

      { title: GatheringDecorator.new(upcoming).display_name, url: h.gathering_path(upcoming) }
    end

    def future_scope
      return Gathering.none unless gathering.gathering_category

      gathering.gathering_category.gatherings
               .where("starts_at > ?", gathering.starts_at)
               .order(:starts_at)
    end

    # Les rassemblements du même type où reporter un point (les 3 prochains).
    def future_gatherings
      future_scope.limit(3).map do |target|
        { id: target.id, label: h.l(target.starts_at.to_date, format: "%A %-d %B").upcase_first }
      end
    end

    def lists
      items = gathering.agenda_items.ordered
                       .includes(:carrier, :author, :rich_text_description, attachments_attachments: :blob,
                                                                             notes: [:rich_text_body, :gathering])
                       .group_by(&:list)
      AgendaItem.lists.keys.map do |list|
        {
          key: list,
          label: AgendaItem.list_label(list),
          hint: LIST_HINTS[list],
          items: (items[list] || []).map { |item| point(item) }
        }
      end
    end

    def point(item)
      note = item.note_for(gathering)
      {
        id: item.id,
        title: item.title,
        done: item.completed?,
        carrier: item.carrier && person(item.carrier),
        author: item.author&.name,
        description_html: rich_html(item.description),
        attachments: item.attachments.map do |file|
          { id: file.id, name: file.filename.to_s, size: h.number_to_human_size(file.byte_size),
            url: h.rails_blob_path(file) }
        end,
        note_html: note && rich_html(note.body),
        earlier_notes: item.earlier_notes(gathering).map do |earlier|
          { date: h.l(earlier.gathering.starts_at.to_date, format: :long), html: rich_html(earlier.body) }
        end,
        urls: {
          update: h.gathering_agenda_item_path(gathering, item),
          toggle: h.toggle_completed_gathering_agenda_item_path(gathering, item),
          move: h.move_gathering_agenda_item_path(gathering, item),
          note: h.gathering_agenda_item_note_path(gathering, item),
          new_decision: h.new_decision_path(gathering_id: gathering.id, agenda_item_id: item.id)
        }
      }
    end

    # Points reportés ailleurs : leurs notes restent ici, là où elles ont été prises.
    def postponed_notes
      gathering.agenda_item_notes
               .joins(:agenda_item)
               .where.not(agenda_items: { gathering_id: gathering.id })
               .includes(:rich_text_body, agenda_item: :gathering)
               .map do |note|
        target = note.agenda_item.gathering
        {
          id: note.id,
          title: note.agenda_item.title,
          html: rich_html(note.body),
          # Le rassemblement cible peut avoir été supprimé (soft delete → nil).
          target: target && {
            label: "Reporté au #{h.l(target.starts_at.to_date, format: :long)}",
            url: h.gathering_path(target)
          }
        }
      end
    end

    def actions
      gathering.gathering_actions.includes(:assignees).map do |action|
        {
          id: action.id,
          label: action.label,
          done: action.completed?,
          assignees: action.assignees.map { |human| person(human) },
          urls: {
            update: h.gathering_gathering_action_path(gathering, action),
            toggle: h.toggle_completed_gathering_gathering_action_path(gathering, action)
          }
        }
      end
    end

    def decisions
      gathering.decisions.recent.includes(:recorded_by, :agenda_item).map do |decision|
        {
          id: decision.id,
          title: decision.title,
          summary: decision.summary,
          taken_at: h.l(decision.taken_at, format: "%-d %B %Y"),
          recorded_by: decision.recorded_by&.name || "—",
          agenda_item_id: decision.agenda_item_id,
          agenda_item_title: decision.agenda_item&.title,
          url: h.decision_path(decision)
        }
      end
    end

    def comments
      gathering.comments.chronological.includes(:rich_text_body, author: :human).map do |comment|
        human = comment.author_human
        {
          id: comment.id,
          author: human ? person(human) : { id: nil, name: comment.author_label, initials: "?", tone: "sand", photo_url: nil },
          html: rich_html(comment.body),
          ago: "il y a #{h.time_ago_in_words(comment.created_at)}",
          at: h.l(comment.created_at, format: :long),
          editable: comment.editable_by?(current_user),
          url: h.comment_path(comment)
        }
      end
    end

    # Les personnes qu'on peut nommer porteur d'un point.
    def people
      Human.order(:name).map { |human| person(human) }
    end

    # Celles à qui on peut confier une action (réglage de leur fiche).
    def action_people
      Human.actions_enabled.order(:name).map { |human| person(human) }
    end

    def person(human)
      name = human.name.to_s
      {
        id: human.id,
        name: name,
        initials: name.split(/[\s-]+/).first(2).map { |part| part[0] }.join.upcase.presence || "?",
        tone: AVATAR_TONES[name.sum % AVATAR_TONES.size],
        photo_url: (human.photo_url(:thumb) if human.respond_to?(:photo?) && human.photo?)
      }
    end

    # HTML d'un texte riche, assaini par Action Text (`render_action_text_content`).
    # nil quand il est vide : la page n'a pas à deviner.
    def rich_html(rich_text)
      return nil if rich_text.blank? || rich_text.to_plain_text.blank?

      rich_text.to_s
    end

    def urls
      {
        index: h.gatherings_path,
        edit: h.edit_gathering_path(gathering),
        destroy: h.gathering_path(gathering),
        agenda: h.sourciers_agenda_path(start_date: gathering.starts_at.to_date.iso8601),
        category: gathering.gathering_category && h.edit_gathering_category_path(gathering.gathering_category),
        create_point: h.gathering_agenda_items_path(gathering),
        reorder: h.reorder_gathering_agenda_items_path(gathering),
        create_action: h.gathering_gathering_actions_path(gathering),
        create_decision: h.decisions_path,
        new_decision: h.new_decision_path(gathering_id: gathering.id),
        update_notes: h.update_notes_gathering_path(gathering),
        update_report: h.update_report_gathering_path(gathering),
        comments: h.comments_path
      }
    end
  end
end
