# frozen_string_literal: true

module Documents
  # Les écrans de la section Documents, côté React : un dossier (ou la racine),
  # l'aperçu d'un fichier, la corbeille. Tout est mis en mots ici ; l'écran ne
  # reçoit que des adresses de Claudy, jamais celles d'Active Storage.
  class PageProps
    def initialize(view:, writer:)
      @view = view
      @writer = writer
      @tree = Documents::Tree.new
    end

    # `fresh` : les fichiers qui viennent d'arriver, montrés d'un éclat.
    def folder(folder, listing:, fresh: [])
      {
        folder: (folder_ref(folder) if folder),
        summary: summary(folder, listing),
        folders: listing.folders.map do |child|
          folder_ref(child).merge(detail: (listing.searching? && child.parent_id ? @tree.path(child.parent_id) : listing.contents(@tree, child.id)))
        end,
        files: listing.files.map { |file| file_row(file, located: listing.searching?).merge(fresh: fresh.include?(file.id)) },
        query: listing.query,
        searching: listing.searching?,
        sort: listing.sort,
        **desk(folder)
      }
    end

    def file(file, previous_id:, next_id:, text:)
      raw = @view.raw_documents_file_path(file, filename: file.name) if viewer(file, text) && %i[text markdown].exclude?(viewer(file, text))
      {
        file: file_row(file),
        viewer: viewer(file, text),
        raw_url: raw,
        text: (text unless viewer(file, text) == :markdown),
        markdown: (markdown(file, text) if viewer(file, text) == :markdown),
        convert_url: (@view.convert_documents_file_path(file) if file.word? && @writer),
        facts: {
          type: [file.kind_label, file.extension&.upcase].compact.uniq.join(" · "),
          folder: file.folder ? { label: @tree.path(file.document_folder_id).presence || file.folder.name, url: @view.documents_folder_path(file.folder) } : { label: "Documents (racine)", url: @view.documents_path },
          by: uploader(file) || "Quelqu’un",
          at: moment(file.created_at),
          entry: entry_ref(file),
          original_name: (file.file.filename.to_s if file.file.filename.to_s != file.name)
        },
        previous: (@view.documents_file_path(previous_id) if previous_id),
        following: (@view.documents_file_path(next_id) if next_id),
        **desk(file.folder)
      }
    end

    def trash(folders:, files:)
      {
        folders: folders.map { |folder| folder_ref(folder).merge(detail: trashed_detail("Dossier", from: folder.parent, at: folder.deleted_at)) },
        files: files.map do |file|
          file_row(file).merge(detail: trashed_detail(file.kind_label, size(file.byte_size), from: file.folder, at: file.deleted_at))
        end,
        purge_url: @view.documents_purge_path,
        restore_url: @view.documents_restore_path,
        **desk(nil, trash_count: folders.size + files.size)
      }
    end

    private

    # Ce que tous ces écrans partagent : l'arbre, le chemin, où partent les gestes.
    def desk(folder, trash_count: Documents::Trash.count)
      {
        # Le chemin jusqu'au dossier ouvert, lui compris.
        path: folder ? @tree.chain(folder.id).map { |node| folder_ref(node) } : [],
        tree: { nodes: branches(nil), root_count: @tree.root_files_count, trash_count: trash_count },
        max_size: DocumentFile::MAX_SIZE,
        can_write: @writer,
        urls: {
          root: @view.documents_path, trash: @view.documents_trash_path, folders: @view.documents_folders_path,
          upload: @view.documents_files_path, write: @view.write_documents_files_path, move: @view.documents_move_path, throw: @view.documents_throw_path
        }
      }
    end

    def branches(parent_id)
      @tree.children(parent_id).map { |node| folder_ref(node).merge(count: node.files_count, children: branches(node.id)) }
    end

    def folder_ref(folder) = { id: folder.id, name: folder.name, url: @view.documents_folder_path(folder.id) }

    def file_row(file, located: false)
      where = "Dans #{@tree.path(file.document_folder_id)}" if located && file.document_folder_id
      {
        id: file.id, name: file.name, url: @view.documents_file_path(file),
        download_url: @view.download_documents_file_path(file),
        exports: (%w[pdf odt].index_with { |as| @view.export_documents_file_path(file, as: as) } if file.markdown?),
        icon: { kind: file.kind, badge: badge(file), thumb: (@view.thumb_documents_file_path(file) if file.thumbnail?) },
        kind_label: file.kind_label,
        size: size(file.byte_size),
        detail: [where, file.kind_label, ["ajouté", ("par #{uploader(file)}" if uploader(file)), day(file.created_at)].compact.join(" ")].compact.join(" · ")
      }
    end

    # L'étiquette du pictogramme : l'extension, sinon le type en clair.
    def badge(file)
      extension = file.extension.to_s.upcase
      extension.present? && extension.length <= 4 ? extension : file.kind_label.first(4).upcase
    end

    # Un document Markdown : le texte mis en forme, et de quoi l'écrire. Les
    # `[[liens]]` sont ceux du Guide : ici, ils restent du texte.
    def markdown(file, text)
      past = file.past_versions.includes(:blob).sort_by { |version| version.blob.created_at }.reverse
      {
        html: Guide::Markdown.new(text, resolve_links: false).to_html,
        body: text,
        base: file.file.blob.id,
        submit_url: @view.content_documents_file_path(file),
        images_url: @view.images_documents_file_path(file),
        modified: (written(file.file.blob, file) if past.any?),
        versions: past.map { |version| { label: [written(version.blob, file), word_label(version.blob)].compact.join(" · "), url: @view.version_documents_file_path(file, version_id: version.id) } }
      }
    end

    # Le fichier Word d'où vient le document se reconnaît parmi ses versions.
    def word_label(blob)
      extension = blob.filename.extension.to_s.downcase
      "fichier #{extension.upcase}" if %w[doc docx].include?(extension)
    end

    # « 30 décembre 2026 à 19h40, par Michael »
    def written(blob, file)
      author = blob.metadata["saved_by"] ? person(User.find_by(id: blob.metadata["saved_by"])) : uploader(file)
      [moment(blob.created_at), ("par #{author}" if author)].compact.join(", ")
    end

    # L'écriture dont ce fichier est la facture, pour qui ouvre la Comptabilité.
    def entry_ref(file)
      return unless file.ledger_document_id && @view.section_readable?(:accounting)

      entry = file.ledger_document&.journal_entries&.min_by(&:id)
      entry && { label: entry.reference, url: @view.finance_journal_entry_path(entry) }
    end

    def moment(time) = "#{I18n.l(time, format: '%-d %B %Y')} à #{ShortHour.call(time.strftime('%H:%M'))}"

    # Ce que la page sait montrer ; le reste se télécharge.
    def viewer(file, text)
      return :markdown if file.markdown? && text

      case file.kind
      when :pdf, :image then file.kind if file.inline?
      when :video, :audio then file.kind
      when :text then :text if text
      end
    end

    def uploader(file) = person(file.uploaded_by)

    def person(user) = user&.linked_human&.name.presence || user&.email.to_s.split("@").first

    def summary(folder, listing)
      if listing.searching?
        "#{count(listing.folders.size + listing.files.size, 'résultat')} pour « #{listing.query} », dans tous les dossiers."
      elsif listing.empty?
        folder ? "Ce dossier est vide." : "Range ici les documents du collectif : PDF, tableurs, photos, tout type de fichier."
      else
        [(count(listing.folders.size, "dossier") if listing.folders.any?),
         ("#{count(listing.files.size, 'fichier')} (#{size(listing.total_bytes)})" if listing.files.any?)].compact.join(" et ").concat(".")
      end
    end

    def trashed_detail(*parts, from:, at:)
      [*parts, ("venait de « #{from.name} »" if from), "jeté #{day(at)}"].compact.join(" · ")
    end

    def size(bytes) = @view.number_to_human_size(bytes, precision: 3)

    def count(number, word) = "#{number} #{word}#{'s' if number > 1}"

    # « aujourd’hui à 14h32 », « hier », « le 12 novembre »
    def day(time)
      date = time.to_date
      return "aujourd’hui à #{ShortHour.call(time.strftime('%H:%M'))}" if date == Date.current
      return "hier" if date == Date.yesterday

      "le #{I18n.l(date, format: date.year == Date.current.year ? '%-d %B' : '%-d %B %Y')}"
    end
  end
end
