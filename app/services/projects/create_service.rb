module Projects
  # Lancer un projet : qui le porte, son premier groupe de tâches, et une note
  # « Pourquoi ce projet » si on a déjà dit pourquoi.
  class CreateService < ServiceBase
    include Writing

    attr_reader :project

    def initialize(author: nil)
      @project = Project.new
      @author = author
      @report_errors = true
    end

    def run(params = {})
      catch_error(context: { params: params }) { run!(params) }
    end

    def run!(params = {})
      Project.transaction do
        assign(project_params(params))
        project.bundles.build(name: Bundle::DEFAULT_NAME, position: 0)
        project.save!
        write_purpose(params.dig(:project, :purpose))
      end
      true
    end

    private

    def write_purpose(html)
      return if ActionText::Content.new(html.to_s).to_plain_text.blank?

      project.notes.create!(title: ProjectNote::PURPOSE_TITLE, body: html, author: @author, editor: @author)
    end
  end
end
