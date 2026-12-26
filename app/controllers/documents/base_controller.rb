module Documents
  # Les Documents du collectif (Michael, 2026-11-12). Section d'accès
  # `:documents` : Sourciers et Administratif, en écriture (`Access::GRANTS`).
  # Un rôle qui n'aurait la section qu'en lecture consulte et télécharge, mais
  # ne voit aucun geste d'écriture (`documents_writer?`), et `AccessControl` lui
  # refuse toute requête autre que GET.
  class BaseController < ::InertiaController
    access_section :documents

    private

    def documents_writer? = section_writable?(:documents)

    def page_props = Documents::PageProps.new(view: helpers, writer: documents_writer?)

    def require_documents_writer!
      return if documents_writer?

      redirect_to documents_path, alert: AccessControl::READ_ONLY
    end

    # Le dossier d'arrivée d'un geste : `""` ou absent = la racine.
    def target_folder(param)
      id = param.to_s.to_i
      id.positive? ? DocumentFolder.kept.find(id) : nil
    end

    def folder_location(folder) = folder ? documents_folder_path(folder) : documents_path

    # Les éléments d'un geste sur une sélection : `folder_ids[]` et `file_ids[]`.
    def selected(scope_folders, scope_files)
      [scope_folders.where(id: ids_param(:folder_ids)).to_a, scope_files.where(id: ids_param(:file_ids)).to_a]
    end

    def ids_param(key) = Array(params[key]).flat_map { |v| v.to_s.split(",") }.map(&:to_i).select(&:positive?).uniq

    def respond_done(message, location:) = redirect_to(location, notice: message, status: :see_other)

    def respond_refused(message, location:) = redirect_to(location, alert: message, status: :see_other)

    # Un geste ramène à la page d'où il part.
    def back_location(fallback = documents_path)
      referer = request.referer.to_s
      referer.start_with?(request.base_url + "/documents") ? referer : fallback
    end

    def plural(count, one, many = "#{one}s") = "#{count} #{count > 1 ? many : one}"
  end
end
