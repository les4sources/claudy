module Chat
  # Créer ou modifier un canal, ouvert par rôle ou privé. Qui le modifie en
  # fait toujours partie : on ne se ferme pas la porte à soi-même.
  class SaveChannel
    def initialize(user:, channel: ChatConversation.new(creator: user))
      @user = user
      @channel = channel
    end

    # Rend le canal enregistré, ou celui qui porte les erreurs.
    def call(name:, about: nil, kind: "channel", roles: [], people: [])
      return @channel if @channel.ping?

      @channel.assign_attributes(name: name, about: about, kind: kind == "private" ? "private" : "channel")
      @channel.access_roles = @channel.channel? ? Array(roles).map(&:to_s).compact_blank.uniq : []
      # Un canal par rôle qu'on ouvre à d'autres rôles que le sien garde
      # sa porte : qui l'enregistre y reste.
      @channel.creator = @user if @channel.channel? && !audience(@channel).include?(@user.id)
      before = @channel.persisted? ? audience(ChatConversation.find(@channel.id)) : []
      fresh = @channel.new_record?
      ChatConversation.transaction do
        next unless @channel.save

        members = @channel.channel? ? audience(@channel) : Directory.new.member_ids & [@user.id, *Array(people).map(&:to_i)]
        # Dans un canal privé, la ligne EST l'accès : les autres s'en vont.
        @channel.memberships.where.not(user_id: members).delete_all if @channel.private?
        add(members, fresh)
      end
      Signal.to(before | audience(@channel)) if @channel.errors.empty?
      @channel
    end

    private

    def audience(channel) = Directory.new.audience(channel).map(&:id)

    # Un canal neuf se lit depuis son premier message ; un canal qu'on rejoint
    # en route commence « tout lu ».
    def add(members, fresh)
      last = fresh ? 0 : @channel.messages.maximum(:id).to_i
      rows = members.map { |id| { conversation_id: @channel.id, user_id: id, last_read_id: last } }
      ChatMembership.insert_all(rows, unique_by: %i[conversation_id user_id]) if rows.any?
    end
  end
end
