module ApplicationCable
  # Le fil du temps réel (la messagerie, 2026-12-30), ouvert avec la session
  # Devise de la page.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = env["warden"]&.user(:user)
      reject_unauthorized_connection unless Chat::Directory.member?(current_user)
    end
  end
end
