module Chat
  # Les messages mis de côté, visibles de leur seul·e propriétaire.
  class SavedMessagesController < BaseController
    def index
      saved = ChatSavedMessage.where(user: current_user, message_id: ChatMessage.kept.visible_to(current_user).select(:id)).order(id: :desc)
      messages = ChatMessage.where(id: saved.map(&:message_id)).index_by(&:id)
      render json: { messages: payload.messages(saved.map { |save| messages[save.message_id] }) }
    end

    def create
      ChatSavedMessage.insert_all([{ user_id: current_user.id, message_id: find_message.id }], unique_by: %i[user_id message_id])
      only_mine
    end

    def destroy
      ChatSavedMessage.where(user: current_user, message_id: params[:message_id]).delete_all
      only_mine
    end
  end
end
