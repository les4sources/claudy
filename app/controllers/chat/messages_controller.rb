module Chat
  class MessagesController < BaseController
    before_action :set_own, only: %i[update destroy]

    def create
      conversation = conversations.find(params[:conversation_id])
      parent = conversation.messages.find(params[:parent_id]).root if params[:parent_id].present?
      files = Array(params[:files]).map { |file| file.permit(:signed_id, :preview_id, :name, :width, :height).to_h.symbolize_keys }
      message = Chat::PostMessage.new(conversation: conversation, author: current_user)
                                 .call(html: params[:html], parent: parent, also: ActiveModel::Type::Boolean.new.cast(params[:also]),
                                       files: files, client_key: params[:key])
      render json: payload.message(message), status: :created
    end

    def update
      body = Chat::Html.clean(params[:html])
      return refuse("Un message vide se supprime, il ne s’enregistre pas.") if body.html.blank? && @message.files.empty?

      if body.html != @message.body_html
        @message.update!(body_html: body.html, body_text: body.text, mentions: body.mentions, mentions_all: body.mentions_all, edited_at: Time.current)
      end
      changed(@message)
    end

    def destroy
      @message.update!(deleted_at: Time.current)
      changed(@message)
    end

    # « Annuler », juste après une suppression.
    def restore
      message = ChatMessage.visible_to(current_user).where(author: current_user).find(params[:id])
      message.update!(deleted_at: nil)
      changed(message)
    end

    # Poser un emoji, ou reprendre le sien.
    def react
      message = find_message
      mine = message.reactions.where(user: current_user, emoji: params[:emoji])
      if mine.exists?
        mine.delete_all
      else
        reaction = message.reactions.new(user: current_user, emoji: params[:emoji])
        return refuse("Ce n’est pas un emoji.") unless reaction.valid?

        ChatReaction.insert_all([{ message_id: message.id, user_id: current_user.id, emoji: reaction.emoji }], unique_by: %i[message_id user_id emoji])
      end
      changed(message)
    end

    # Tout redevient à lire à partir de ce message.
    def unread
      message = find_message
      ChatMembership.where(conversation_id: message.conversation_id, user: current_user).update_all(last_read_id: message.id - 1)
      only_mine
    end

    private

    # On ne modifie et on ne supprime que ce qu'on a écrit.
    def set_own
      @message = find_message
      refuse("Seule la personne qui a écrit ce message peut le changer.", :forbidden) if @message.author_id != current_user.id
    end
  end
end
