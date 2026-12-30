module Projects
  # Déposer des fichiers ; les renommer, les ranger ou les jeter se fait dans la
  # section Documents.
  class DocumentsController < BaseController
    def create
      return redirect_to(back, alert: "Choisis au moins un fichier.") if uploads.empty?

      result = AddDocuments.new(project: @project, user: current_user).call(uploads)
      count = result.files.size
      flash[:notice] = count > 1 ? "#{count} documents déposés." : "« #{result.files.first.name} » est déposé." if count.positive?
      flash[:alert] = result.errors.join(" · ") if result.errors.any?
      redirect_to back
    end

    private

    # Inertia envoie les fichiers en objet numéroté (`files[0]`), un formulaire
    # classique en liste (`files[]`).
    def uploads
      files = params[:files]
      (files.respond_to?(:values) ? files.values : Array(files)).compact_blank
    end
  end
end
