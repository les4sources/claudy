module Chat
  # Les fichiers des messages, derrière l'accès à leur conversation. Répond aux
  # demandes partielles (`Range`), que Safari exige pour lire une vidéo.
  class FilesController < BaseController
    include ActiveStorage::FileServer

    before_action :set_file

    def show
      # Un document qui ne s'affiche pas dans la page se télécharge toujours.
      inline = params[:download].blank? && @file.kind != "doc"
      serve(@file.file.blob, disposition: inline ? "inline" : "attachment")
    end

    def preview
      return head(:not_found) unless @file.preview.attached? && ChatFile::IMAGE_TYPES.include?(@file.preview.blob.content_type)

      serve(@file.preview.blob, disposition: "inline")
    end

    private

    def set_file
      @file = ChatFile.where(message_id: ChatMessage.kept.visible_to(current_user).select(:id)).find(params[:id])
    end

    def serve(blob, disposition:)
      response.headers["Cache-Control"] = "private, max-age=86400"
      # Un MOV d'iPhone est un MP4 à l'étiquette près : Chrome et Firefox ne
      # l'ouvrent que sous ce nom.
      type = %w[video/quicktime video/x-m4v].include?(blob.content_type) && disposition == "inline" ? "video/mp4" : blob.content_type
      header = ActionDispatch::Http::ContentDisposition.format(disposition: disposition, filename: @file.name)
      return redirect_to(blob.url(disposition: disposition), allow_other_host: true) unless blob.service.respond_to?(:path_for)

      serve_file blob.service.path_for(blob.key), content_type: type, disposition: header
    end
  end
end
