module Chat
  # Le ping avec ces personnes : celui qui existe déjà, sinon un nouveau.
  class OpenPing
    def self.call(user:, people:)
      ids = Directory.new.member_ids & Array(people).map(&:to_i)
      ids -= [user.id]
      return if ids.empty?

      members = [user.id, *ids]
      key = ChatConversation.ping_key_for(members)
      ping = ChatConversation.find_by(ping_key: key)
      return ping if ping

      ChatConversation.transaction do
        created = ChatConversation.create!(kind: "ping", creator: user, ping_key: key)
        ChatMembership.insert_all!(members.map { |id| { conversation_id: created.id, user_id: id } })
        created
      end
    rescue ActiveRecord::RecordNotUnique
      ChatConversation.find_by!(ping_key: key)
    end
  end
end
