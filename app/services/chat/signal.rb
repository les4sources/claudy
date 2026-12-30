module Chat
  # Prévenir les écrans ouverts qu'il y a du nouveau. Le signal ne porte jamais
  # le message : chaque écran redemande ce qu'il a le droit de lire
  # (`Chat::HomeController#sync`). Une panne ici ne doit pas faire échouer un
  # envoi : les écrans se remettent à jour tout seuls peu après.
  module Signal
    module_function

    def stream(user_id) = "chat:#{user_id}"

    def sync(conversation) = to(Directory.new.audience(conversation).map(&:id))

    def to(user_ids, data = { t: "sync" })
      Array(user_ids).uniq.each { |id| ActionCable.server.broadcast(stream(id), data) }
    rescue StandardError => e
      Rails.logger.warn("[messagerie] signal perdu : #{e.class} #{e.message}")
    end
  end
end
