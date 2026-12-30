# La messagerie en direct : « il y a du nouveau » et « untel écrit… ». Aucun
# message n'y passe (cf. `Chat::Signal`).
class ChatChannel < ApplicationCable::Channel
  def subscribed
    stream_from Chat::Signal.stream(current_user.id)
  end

  def typing(data)
    conversation = ChatConversation.visible_to(current_user).find_by(id: data["conversation"])
    return if conversation.nil?

    others = Chat::Directory.new.audience(conversation).map(&:id) - [current_user.id]
    Chat::Signal.to(others, { t: "typing", conversation: conversation.id, thread: data["thread"], by: current_user.id })
  end
end
