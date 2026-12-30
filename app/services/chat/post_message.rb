module Chat
  # Envoyer un message, ou une réponse dans un fil.
  #
  # `client_key` est tiré par l'écran : le même envoi reparti après une coupure
  # retrouve son message au lieu d'en écrire un second.
  class PostMessage
    class Refused < StandardError; end

    def initialize(conversation:, author:)
      @conversation = conversation
      @author = author
    end

    def call(html:, parent: nil, also: false, files: [], client_key: nil)
      existing = client_key.present? && ChatMessage.find_by(author: @author, client_key: client_key)
      return existing if existing

      body = Html.clean(html)
      files = Array(files).first(ChatFile::MAX_PER_MESSAGE)
      raise Refused, "Écris quelque chose ou joins un fichier." if body.html.blank? && files.empty?

      message = ChatMessage.transaction do
        created = @conversation.messages.create!(
          author: @author, parent: parent, also_in_channel: parent.present? && also == true, client_key: client_key.presence,
          body_html: body.html, body_text: body.text, mentions: body.mentions, mentions_all: body.mentions_all
        )
        attach(created, files)
        parent ? follow(parent, created) : mark_read(created)
        created.touched!
        created
      end
      Signal.sync(@conversation)
      message
    rescue ActiveRecord::RecordNotUnique
      ChatMessage.find_by!(author: @author, client_key: client_key)
    rescue ActiveRecord::RecordInvalid => e
      raise Refused, e.record.errors.full_messages.to_sentence
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      raise Refused, "Un fichier n’est pas arrivé jusqu’ici. Joins-le à nouveau."
    end

    private

    def attach(message, files)
      files.each_with_index do |given, index|
        file = message.files.new(name: given[:name], position: index, width: given[:width].presence, height: given[:height].presence)
        file.file.attach(given[:signed_id].to_s)
        file.preview.attach(given[:preview_id]) if given[:preview_id].present?
        file.save!
      end
    end

    # Ce que j'écris est lu par moi, avec tout ce qui précède.
    def mark_read(message)
      ChatMembership.where(conversation: @conversation, user: @author).update_all(last_read_id: message.id)
    end

    # Suivent le fil : qui l'a ouvert, qui y répond, qui y est mentionné.
    def follow(root, reply)
      audience = Directory.new.audience(@conversation).map(&:id)
      concerned = reply.mentions_all ? audience : [root.author_id, *root.mentions, *reply.mentions] & audience
      others = concerned.uniq - [@author.id]
      if others.any?
        rows = others.map { |id| { message_id: root.id, user_id: id, last_read_id: reply.id - 1 } }
        ChatThreadFollow.insert_all(rows, unique_by: %i[user_id message_id])
      end
      ChatThreadFollow.upsert({ message_id: root.id, user_id: @author.id, last_read_id: reply.id }, unique_by: %i[user_id message_id])
      mark_read(reply) if reply.also_in_channel
    end
  end
end
