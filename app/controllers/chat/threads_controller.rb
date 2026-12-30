module Chat
  class ThreadsController < BaseController
    LIMIT = 40

    # Les fils que je suis, le plus récemment animé d'abord, avec leurs deux
    # dernières réponses.
    def index
      roots = ChatMessage.visible_to(current_user).where(id: ChatThreadFollow.where(user: current_user).select(:message_id))
      last = ChatMessage.kept.where(parent_id: roots.select(:id)).group(:parent_id).order(Arel.sql("MAX(id) DESC")).limit(LIMIT).maximum(:id)
      records = ChatMessage.where(id: last.keys).index_by(&:id)
      tails = ChatMessage.kept.where(parent_id: last.keys).order(:id).group_by(&:parent_id).transform_values { |list| list.last(2) }
      props = payload.messages(records.values + tails.values.flatten).index_by { |message| message[:id] }
      render json: { threads: last.keys.map { |id| { root: props[id], tail: tails.fetch(id, []).map { |reply| props[reply.id] } } } }
    end

    def show
      render json: payload.thread(root)
    end

    def read
      last = params[:last_id].to_i
      ChatThreadFollow.where(user: current_user, message: root).where(last_read_id: ...last).update_all(last_read_id: last)
      only_mine
    end

    private

    # Un premier message supprimé garde son fil ouvert.
    def root = @root ||= ChatMessage.visible_to(current_user).find(params[:message_id]).root
  end
end
