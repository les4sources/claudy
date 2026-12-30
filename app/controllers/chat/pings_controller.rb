module Chat
  class PingsController < BaseController
    def create
      ping = Chat::OpenPing.call(user: current_user, people: params[:people])
      return refuse("Choisis au moins une personne.") if ping.nil?

      render json: { id: ping.id, conversations: payload.conversations }
    end
  end
end
