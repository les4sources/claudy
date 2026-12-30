module Projects
  # Déposer des fichiers dans un projet : ils vivent dans la section Documents,
  # au dossier « Projets › <nom du projet> », créé au premier dépôt. Un seul
  # fichier, visible aux deux endroits.
  class AddDocuments
    ROOT = "Projets".freeze

    def self.folder_name(name) = name.to_s.squish.delete("/\\").first(170)

    def initialize(project:, user:)
      @project = project
      @user = user
    end

    def call(uploads)
      Documents::Upload.new(folder: folder, user: @user).call(uploads)
    end

    # À la corbeille, il n'est plus le dossier du projet : on en refait un.
    def folder
      current = @project.document_folder
      return current if current && !current.trashed?

      DocumentFolder.transaction do
        root = DocumentFolder.kept.where(parent_id: nil).find { |one| AccentFolding.fold(one.name) == AccentFolding.fold(ROOT) } ||
               DocumentFolder.create!(name: ROOT, created_by: @user)
        name = DocumentFolder.available_name(self.class.folder_name(@project.name), root.id)
        DocumentFolder.create!(name: name, parent: root, created_by: @user).tap { |made| @project.update_columns(document_folder_id: made.id) }
      end
    end
  end
end
