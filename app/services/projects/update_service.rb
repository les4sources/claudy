module Projects
  class UpdateService < ServiceBase
    include Writing

    attr_reader :project

    def initialize(project:)
      @project = project
      @report_errors = true
    end

    def run(params = {})
      catch_error(context: { params: params }) { run!(params) }
    end

    def run!(params = {})
      former_name = project.name
      Project.transaction do
        assign(project_params(params))
        project.save!
        rename_folder(former_name)
      end
      true
    end

    private

    # Son dossier de documents le suit, sauf si quelqu'un l'a renommé à la main.
    def rename_folder(former_name)
      folder = project.document_folder
      return if folder.nil? || folder.trashed? || project.name == former_name || folder.name != AddDocuments.folder_name(former_name)

      folder.update!(name: DocumentFolder.available_name(AddDocuments.folder_name(project.name), folder.parent_id, except: folder.id))
    end
  end
end
