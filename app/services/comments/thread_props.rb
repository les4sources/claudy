# Le fil de commentaires d'un objet pour un écran React : le pendant de
# `Comments::ThreadComponent` (Slim). La page le passe tel quel à
# `CommentThread` (app/frontend/components/comments/CommentThread.tsx), qui
# écrit par `CommentsController`.
module Comments
  class ThreadProps
    def initialize(commentable:, current_user:, view:)
      @commentable = commentable
      @current_user = current_user
      @view = view
    end

    def to_h
      {
        dom_id: Comment.thread_dom_id(commentable),
        comments: comments,
        create_url: view.comments_path,
        commentable_type: commentable.class.name,
        commentable_id: commentable.id,
        editor: {
          direct_upload_url: view.rails_direct_uploads_url,
          blob_url_template: view.rails_service_blob_url(":signed_id", ":filename")
        }
      }
    end

    private

    attr_reader :commentable, :current_user, :view

    def comments
      commentable.comments.chronological.includes(:rich_text_body, author: :human).map do |comment|
        {
          id: comment.id,
          author: AvatarProps.for(comment.author_human, name: comment.author_label),
          at: "il y a #{view.time_ago_in_words(comment.created_at)}#{' · modifié' if comment.updated_at > comment.created_at + 1.minute}",
          html: comment.body.to_s,
          mine: comment.author_id == current_user&.id,
          editable: comment.editable_by?(current_user),
          url: view.comment_path(comment)
        }
      end
    end
  end
end
