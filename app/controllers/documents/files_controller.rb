module Documents
  # Un fichier : son aperçu (`show`), l'envoi (`create`), renommer (`update`)
  # et ses sorties, toutes derrière la section d'accès — jamais une
  # adresse publique d'Active Storage :
  # - `download` : le fichier, sous son nom dans Claudy ;
  # - `export` : un document Markdown, écrit en PDF ou en ODT ;
  # - `raw` : affiché dans la page (PDF, photo, vidéo, son) ;
  # - `thumb` : la vignette d'une photo.
  # Un document Markdown se modifie aussi sur place (`content`) ; ses contenus
  # remplacés se téléchargent (`version`). Un document Word en devient un (`convert`).
  class FilesController < BaseController
    before_action :require_documents_writer!, only: %i[create write update content add_image convert]
    before_action :set_file, only: %i[show update content add_image image convert version download export raw thumb]

    TEXT_PREVIEW_BYTES = 200.kilobytes

    def show
      return redirect_to(documents_trash_path, alert: "Ce fichier est à la corbeille.") if @file.trashed?

      siblings = DocumentFile.kept.where(document_folder_id: @file.document_folder_id).order(Arel.sql(AccentFolding.sql("name"))).pluck(:id)
      position = siblings.index(@file.id)
      render inertia: page_props.file(@file, previous_id: (siblings[position - 1] if position&.positive?),
                                             next_id: (siblings[position + 1] if position),
                                             text: (text_preview if @file.markdown? || @file.kind == :text)).merge(writing: params[:ecrire].present?)
    end

    # `stay` : des fichiers lâchés sur un AUTRE dossier que celui qu'on regarde ;
    # on reste où l'on est. Sinon le dossier s'affiche, ses nouveaux en évidence.
    def create
      folder = target_folder(params[:folder_id])
      result = Documents::Upload.new(folder: folder, user: current_user).call(params[:files])
      created = result.files.size
      if created.positive?
        flash[:notice] = "#{plural(created, 'fichier envoyé', 'fichiers envoyés')} dans #{folder ? "« #{folder.name} »" : 'Documents'}."
      end
      alert = result.errors.join(" · ").presence || ("Choisis au moins un fichier." if created.zero?)
      flash[:alert] = alert if alert

      fresh = result.files.map(&:id).join(",").presence
      here = folder ? documents_folder_path(folder, nouveaux: fresh) : documents_path(nouveaux: fresh)
      redirect_to (params[:stay].present? ? back_location : here), status: :see_other
    rescue ActiveRecord::RecordNotFound
      respond_refused("Ce dossier n’existe plus.", location: documents_path)
    end

    # Un document neuf s'ouvre tout de suite dans l'éditeur.
    def write
      file = Documents::Write.new(folder: target_folder(params[:folder_id]), user: current_user).call(params[:name])
      return redirect_to(documents_file_path(file, ecrire: 1), status: :see_other) if file.persisted?

      respond_refused(params[:name].blank? ? "Donne un nom au document." : file.errors.full_messages.to_sentence, location: back_location)
    rescue ActiveRecord::RecordNotFound
      respond_refused("Ce dossier n’existe plus.", location: documents_path)
    end

    # Renommer : l'extension d'origine reste, même si on l'efface en tapant.
    def update
      old = @file.name
      name = params.dig(:file, :name).to_s.squish
      ext = File.extname(old)
      name = "#{name}#{ext}" if name.present? && ext.present? && !name.downcase.end_with?(ext.downcase)
      if @file.update(name: name)
        respond_done(old == @file.name ? "Le nom n’a pas changé." : "« #{old} » s’appelle maintenant « #{@file.name} ».", location: back_location(folder_location(@file.folder)))
      else
        respond_refused(@file.errors.full_messages.to_sentence, location: back_location)
      end
    end

    def content
      changed = Documents::SaveText.new(file: @file, user: current_user).call(text: params[:text], base: params[:base])
      respond_done(changed ? "« #{@file.name} » est enregistré." : "Rien n’a changé.", location: documents_file_path(@file))
    rescue Documents::SaveText::Refused => e
      redirect_to documents_file_path(@file), inertia: { errors: { text: e.message } }, status: :see_other
    end

    # L'éditeur envoie une image et attend l'adresse à écrire dans le texte.
    def add_image
      blob = Documents::Images.add(@file, params[:image])
      render json: { url: image_documents_file_path(@file.id, image_id: blob.id) }, status: :created
    rescue Documents::Images::Refused => e
      render json: { error: e.message }, status: :unprocessable_content
    end

    def image
      blob = @file.images.attachments.find_by!(blob_id: params[:image_id]).blob
      serve_blob(blob, disposition: "inline", filename: blob.filename.to_s)
    end

    def convert
      images = Documents::ConvertWord.new(file: @file, user: current_user).call
      left = " #{plural(images, 'image n’a pas été reprise', 'images n’ont pas été reprises')} : le fichier Word reste dans les versions précédentes." if images.positive?
      respond_done("« #{@file.name} » se lit et se modifie maintenant ici.#{left}", location: documents_file_path(@file))
    rescue Documents::ConvertWord::Refused => e
      respond_refused(e.message, location: documents_file_path(@file))
    end

    def version
      past = @file.past_versions.find(params[:version_id])
      stamp = past.blob.created_at.strftime("%Y-%m-%d %Hh%M")
      serve_blob(past.blob, disposition: "attachment", filename: "#{File.basename(@file.name, '.*')} (#{stamp})#{File.extname(past.blob.filename.to_s).presence || File.extname(@file.name)}")
    end

    def download
      serve(disposition: "attachment")
    end

    EXPORTS = {
      "pdf" => [Documents::Export::Pdf, "application/pdf"],
      "odt" => [Documents::Export::Odt, Documents::Export::Odt::MIME]
    }.freeze

    def export
      return head(:not_found) unless @file.markdown?

      writer, type = EXPORTS.fetch(params[:as])
      name = File.basename(@file.name, ".*")
      send_data writer.new(@file.text, title: name).render, type: type, disposition: "attachment", filename: "#{name}.#{params[:as]}"
    end

    def raw
      media = @file.inline? || @file.content_type.start_with?("video/", "audio/")
      serve(disposition: media ? "inline" : "attachment")
    end

    def thumb
      return head(:not_found) unless @file.thumbnail?

      variant = @file.file.variant(resize_to_limit: [480, 480], format: :webp).processed
      serve_blob(variant.image.blob, disposition: "inline", filename: "#{File.basename(@file.name, '.*')}.webp")
    rescue StandardError => e
      Rails.logger.warn("[documents] vignette impossible pour ##{@file.id} : #{e.class} #{e.message}")
      serve(disposition: "inline")
    end

    private

    def set_file
      @file = DocumentFile.find(params[:id].to_i)
    end

    def serve(disposition:)
      serve_blob(@file.file.blob, disposition: disposition, filename: @file.name)
    end

    # Sur le disque du serveur (le service de Claudy), `send_file` lit par
    # morceaux sans tout charger en mémoire ; ailleurs, on lit le blob.
    def serve_blob(blob, disposition:, filename:)
      type = blob.content_type.presence || "application/octet-stream"
      response.headers["Cache-Control"] = "private, max-age=300"
      service = blob.service
      if service.respond_to?(:path_for)
        send_file service.path_for(blob.key), type: type, disposition: disposition, filename: filename
      else
        send_data blob.download, type: type, disposition: disposition, filename: filename
      end
    end

    def text_preview
      @file.text(@file.markdown? ? DocumentFile::MARKDOWN_MAX : TEXT_PREVIEW_BYTES)
    rescue StandardError
      nil
    end
  end
end
