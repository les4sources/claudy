module Chat
  class ConversationsController < BaseController
    before_action :set_conversation, except: :create

    # Une page de messages : la dernière, celle d'avant (`before`), ou autour
    # d'un message retrouvé (`around`).
    def show
      render json: payload.page(@conversation, before: params[:before].presence&.to_i, around: params[:around].presence&.to_i)
    end

    def create
      save(Chat::SaveChannel.new(user: current_user), :created)
    end

    def update
      return refuse("Un ping ne se modifie pas.") if @conversation.ping?

      save(Chat::SaveChannel.new(user: current_user, channel: @conversation), :ok)
    end

    # Lu jusqu'à ce message : jamais en arrière, deux écrans peuvent se croiser.
    def read
      ChatMembership.where(conversation: @conversation, user: current_user).where(last_read_id: ...params[:last_id].to_i)
                    .update_all(last_read_id: params[:last_id].to_i)
      only_mine
    end

    def settings
      membership = ChatMembership.find_by!(conversation: @conversation, user: current_user)
      return refuse("Réglage inconnu.") unless membership.update(params.permit(:favorite, :notify))

      only_mine
    end

    # Tous les fichiers de la conversation, fils compris, du plus récent au plus ancien.
    def files
      messages = @conversation.messages.kept.where(id: ChatFile.select(:message_id)).order(id: :desc).limit(60)
      render json: { messages: payload.messages(messages) }
    end

    private

    def set_conversation
      @conversation = conversations.find(params[:id])
    end

    def save(service, status)
      channel = service.call(name: params[:name], about: params[:about], kind: params[:kind], roles: params[:roles], people: params[:people])
      return refuse(channel.errors.full_messages.to_sentence) if channel.errors.any?

      render json: { id: channel.id, conversations: payload.conversations }, status: status
    end
  end
end
