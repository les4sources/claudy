module Chat
  # Ce que la messagerie montre à UNE personne, en JSON : ses conversations avec
  # ce qui reste à lire, et des messages prêts à afficher. Tout est lu par lots :
  # une page de messages coûte le même nombre de requêtes qu'un seul.
  class Payload
    PAGE = 50

    attr_reader :user

    def initialize(user, directory: Directory.new)
      @user = user
      @directory = directory
    end

    def people = @directory.to_props

    # --- Les conversations ---

    def conversations
      list = ChatConversation.visible_to(user).to_a
      mine = own_memberships(list)
      members = ChatMembership.where(conversation_id: list.reject(&:channel?).map(&:id)).pluck(:conversation_id, :user_id).group_by(&:first)
      unread = unread_counts
      latest = ChatMessage.kept.in_channel.where(conversation_id: list.map(&:id)).group(:conversation_id).maximum(:created_at)
      list.map do |conversation|
        membership = mine.fetch(conversation.id)
        fresh, hot = unread.fetch(conversation.id, [0, 0])
        {
          id: conversation.id, kind: conversation.kind, name: conversation.name, about: conversation.about, roles: conversation.access_roles,
          people: people_in(conversation, members.fetch(conversation.id, []).map(&:last)),
          favorite: membership.favorite, notify: membership.notify, lastRead: membership.last_read_id,
          # Un ping compte tous ses messages ; un canal, seulement ceux qui nous visent.
          unread: fresh, hot: conversation.ping? ? fresh : hot,
          lastAt: ms(latest[conversation.id] || conversation.created_at)
        }
      end
    end

    # Les réponses à lire dans les fils que je suis. Une réponse montrée aussi
    # dans la conversation s'y compte, pas deux fois.
    def threads_unread = thread_counts.values.sum

    def saved_count = ChatSavedMessage.where(user: user, message_id: ChatMessage.kept.visible_to(user).select(:id)).count

    # --- Les messages ---

    def messages(records)
      records = records.to_a
      preload(records)
      records.map { |message| message_props(message) }
    end

    def message(record) = messages([record]).first

    # Une page de la conversation : les plus récents, ceux d'avant `before`, ou
    # tout depuis un peu avant `around` (aller à un message retrouvé).
    def page(conversation, before: nil, around: nil)
      scope = readable(conversation.messages.in_channel)
      if around
        from = scope.where(id: ..around).order(id: :desc).limit(PAGE / 2).pluck(:id).last || around
        records = scope.where(id: from..).order(:id).to_a
      else
        scope = scope.where(id: ...before) if before
        records = scope.order(id: :desc).limit(PAGE).to_a.reverse
      end
      { messages: messages(records), more: records.any? && readable(conversation.messages.in_channel).where(id: ...records.first.id).exists? }
    end

    # Un fil : son premier message, puis les réponses.
    def thread(root)
      { root: message(root), replies: messages(root.replies.kept.order(:id)) }
    end

    def thread_counts
      @thread_counts ||= ChatThreadFollow
        .where(user: user, message_id: ChatMessage.visible_to(user).select(:id))
        .joins("JOIN chat_messages r ON r.parent_id = chat_thread_follows.message_id AND r.id > chat_thread_follows.last_read_id AND r.deleted_at IS NULL AND NOT r.also_in_channel")
        .where("r.author_id IS DISTINCT FROM ?", user.id)
        .group("chat_thread_follows.message_id").count
    end

    private

    # Un ping garde le nom de qui n'a plus de compte actif : c'est son titre.
    def people_in(conversation, ids) = conversation.ping? ? ids.sort : @directory.audience(conversation, membership_ids: ids).map(&:id)

    # Un message supprimé disparaît, sauf s'il porte un fil : les réponses des
    # autres restent, sous « Message supprimé ».
    def readable(scope)
      scope.where("chat_messages.deleted_at IS NULL OR EXISTS (SELECT 1 FROM chat_messages r WHERE r.parent_id = chat_messages.id AND r.deleted_at IS NULL)")
    end

    # Une conversation ouverte à mon rôle après coup n'a pas encore ma ligne :
    # elle naît « tout lu », pas avec des mois de messages en retard.
    def own_memberships(list)
      mine = ChatMembership.where(user: user, conversation_id: list.map(&:id)).index_by(&:conversation_id)
      missing = list.reject { |conversation| mine.key?(conversation.id) }
      return mine if missing.empty?

      last = ChatMessage.where(conversation_id: missing.map(&:id)).group(:conversation_id).maximum(:id)
      rows = missing.map { |conversation| { conversation_id: conversation.id, user_id: user.id, last_read_id: last[conversation.id] || 0 } }
      ChatMembership.insert_all(rows, unique_by: %i[conversation_id user_id])
      ChatMembership.where(user: user, conversation_id: list.map(&:id)).index_by(&:conversation_id)
    end

    def unread_counts
      ChatMessage.kept.in_channel
                 .joins("JOIN chat_memberships m ON m.conversation_id = chat_messages.conversation_id AND m.user_id = #{user.id.to_i}")
                 .where("chat_messages.id > m.last_read_id AND chat_messages.author_id IS DISTINCT FROM ?", user.id)
                 .group(:conversation_id)
                 .pluck(:conversation_id, Arel.sql("COUNT(*)"),
                        Arel.sql("COUNT(*) FILTER (WHERE chat_messages.mentions_all OR #{user.id.to_i} = ANY(chat_messages.mentions))"))
                 .to_h { |id, fresh, hot| [id, [fresh, hot]] }
    end

    def preload(records)
      ActiveRecord::Associations::Preloader.new(records: records, associations: [:reactions, { files: { file_attachment: :blob, preview_attachment: :blob } }]).call
      ids = records.map(&:id)
      @kept = ChatSavedMessage.where(user: user, message_id: ids).pluck(:message_id).to_set
      @replies = ChatMessage.kept.where(parent_id: ids).order(:id).pluck(:parent_id, :author_id, :created_at).group_by(&:first)
      @followed = ChatThreadFollow.where(user: user, message_id: records.map { |record| record.parent_id || record.id }).pluck(:message_id).to_set
    end

    def message_props(message)
      replies = @replies.fetch(message.id, [])
      props = {
        id: message.id, convId: message.conversation_id, parentId: message.parent_id, key: message.client_key,
        by: message.author_id, at: ms(message.created_at), also: message.also_in_channel,
        deleted: message.deleted?, html: "", text: "", files: [], reacts: [], edited: false, forMe: false, kept: false,
        replies: replies.size, replyPeople: replies.map(&:second).compact.uniq.last(3), lastReplyAt: (ms(replies.last.third) if replies.any?),
        threadUnread: thread_counts.fetch(message.id, 0), followed: @followed.include?(message.parent_id || message.id)
      }
      return props if message.deleted?

      props.merge(
        html: message.body_html, text: message.body_text, edited: message.edited_at.present?,
        forMe: message.for?(user), kept: @kept.include?(message.id),
        files: message.files.map { |file| file_props(file) },
        reacts: message.reactions.group_by(&:emoji).map { |emoji, list| { emoji: emoji, who: list.map(&:user_id) } }
      )
    end

    def file_props(file)
      routes = Rails.application.routes.url_helpers
      { id: file.id, kind: file.kind, name: file.name, size: file.file.blob&.byte_size.to_i, width: file.width, height: file.height,
        src: routes.chat_file_path(file), preview: (routes.preview_chat_file_path(file) if file.preview.attached?) }
    end

    def ms(time) = (time.to_f * 1000).round
  end
end
