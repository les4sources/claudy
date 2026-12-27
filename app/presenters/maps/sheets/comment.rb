module Maps
  module Sheets
    # Un fil de commentaires, posé sur un point de la carte.
    class Comment < Base
      def to_h
        root = record.map_comments.roots.first
        {
          kind: "comment",
          id: id,
          can_edit: can_edit,
          title: root ? "Fil de #{root.author.display_name}" : "Commentaire",
          resolved: root&.resolved_at ? "Résolu le #{time(root.resolved_at)}" : nil,
          messages: root ? root.thread.map { |message| message_props(message) } : [],
          urls: root && {
            reply: view.reply_map_comment_path(root),
            toggle: root.resolved_at ? view.reopen_map_comment_path(root) : view.resolve_map_comment_path(root)
          }
        }
      end

      private

      def message_props(message)
        {
          id: message.id,
          author: message.author.display_name,
          avatar: AvatarProps.for(message.author.linked_human, name: message.author.display_name),
          ago: view.map_comment_relative_time(message.created_at),
          at: time(message.created_at),
          body: message.body,
          root: message.root?,
          # On ne supprime que les siens.
          remove_url: (view.map_comment_path(message) if message.removable_by?(view.current_user))
        }
      end
    end
  end
end
