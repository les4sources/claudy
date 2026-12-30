module Chat
  # La messagerie interne (Michael, 2026-12-30) : du JSON pour la bulle de la
  # coquille. Tout compte de Claudy y a droit, quel que soit son rôle, porteurs
  # d'activité restreints compris ; ce qu'on y lit dépend ensuite de chaque
  # conversation (`ChatConversation.visible_to`), jamais de la section d'accès.
  class BaseController < ::BaseController
    access_section :everyone
    skip_before_action :restrict_experience_carriers

    before_action { response.headers["Cache-Control"] = "no-store" }

    rescue_from(ActiveRecord::RecordNotFound) { refuse("Ce message ou ce canal n’est plus accessible.", :not_found) }
    rescue_from(Chat::PostMessage::Refused) { |error| refuse(error.message) }

    private

    def payload = @payload ||= Chat::Payload.new(current_user)

    def conversations = ChatConversation.visible_to(current_user)

    # Un message que je peux lire. `kept` : pas supprimé.
    def find_message(id = params[:message_id] || params[:id]) = ChatMessage.kept.visible_to(current_user).find(id)

    def refuse(message, status = :unprocessable_content) = render(json: { error: message }, status: status)

    # Après un geste : le message à jour, et les autres écrans prévenus.
    def changed(message)
      message.touched!
      Chat::Signal.sync(message.conversation)
      render json: payload.message(message.reload)
    end

    # Ce que je lis ou garde ne concerne que mes propres écrans.
    def only_mine
      Chat::Signal.to(current_user.id)
      head :no_content
    end
  end
end
