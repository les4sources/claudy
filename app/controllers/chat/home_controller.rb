module Chat
  # L'état de la messagerie : tout à l'ouverture de Claudy (`show`), puis ce qui
  # a bougé (`sync`), à chaque signal ou à intervalle régulier.
  class HomeController < BaseController
    # Deux envois simultanés ne s'enregistrent pas forcément dans l'ordre de
    # leur heure : on relit un peu en arrière, l'écran reconnaît les doublons.
    OVERLAP = 5.seconds
    LIMIT = 200

    def show
      render json: state.merge(
        me: current_user.id,
        roles: Access::ROLES.slice(*Access::TEAM_ROLES).map { |key, role| { key: key, label: role[:label], group: Chat::Directory::GROUPS.fetch(key, role[:label]) } },
        people: payload.people,
        # Ce qui est arrivé pendant mon absence : l'écran en fait des toasts, une
        # seule fois (il retient le dernier message annoncé).
        arrivals: payload.messages(arrivals)
      )
    end

    def sync
      since = Time.zone.at(params[:since].to_i / 1000.0)
      touched = ChatMessage.visible_to(current_user).where(touched_at: since..).order(:id).limit(LIMIT + 1).to_a
      props = state
      # Trop de retard (ordinateur resté en veille) : l'écran relit ce qu'il montre.
      props[:stale] = touched.size > LIMIT
      props[:messages] = props[:stale] ? [] : payload.messages(touched)
      props[:people] = payload.people if people_changed?(since)
      render json: props
    end

    def search
      words = params[:q].to_s.split.first(6)
      return render(json: { messages: [] }) if words.join.length < 2

      scope = ChatMessage.kept.visible_to(current_user).left_joins(:files)
      words.each do |word|
        scope = scope.where("#{AccentFolding.sql('chat_messages.body_text')} LIKE :word OR #{AccentFolding.sql('chat_files.name')} LIKE :word", word: AccentFolding.pattern(word))
      end
      ids = scope.distinct.order(id: :desc).limit(20).pluck(:id)
      render json: { messages: payload.messages(ChatMessage.where(id: ids).order(id: :desc)) }
    end

    private

    def state
      cursor = ((Time.current - OVERLAP).to_f * 1000).to_i
      { cursor: cursor, conversations: payload.conversations, threadsUnread: payload.threads_unread, savedCount: payload.saved_count }
    end

    # Le dernier message non lu de chaque conversation qui doit me prévenir.
    def arrivals
      latest = ChatMessage.kept.in_channel.visible_to(current_user)
                          .joins("JOIN chat_memberships m ON m.conversation_id = chat_messages.conversation_id AND m.user_id = #{current_user.id.to_i}")
                          .where("chat_messages.id > m.last_read_id AND chat_messages.author_id IS DISTINCT FROM ?", current_user.id)
                          .where("m.notify = 'all' OR (m.notify = 'mentions' AND (chat_messages.mentions_all OR ? = ANY(chat_messages.mentions)))", current_user.id)
      ChatMessage.where(id: latest.group(:conversation_id).select("MAX(chat_messages.id)")).order(id: :desc).limit(3)
    end

    def people_changed?(since)
      [User.maximum(:updated_at), Human.unscoped.maximum(:updated_at)].compact.any? { |time| time >= since }
    end
  end
end
