module Projects
  # Les gestes à l'intérieur d'un projet. L'écran est toujours sa page
  # (`ProjectsController#show`) : on y revient, là où l'on était.
  class BaseController < InertiaController
    include ProjectPlace

    before_action :set_project

    private

    def set_project
      @project = Project.find(params[:project_id])
    end

    def back = request.referer.present? ? url_from(request.referer) || project_path(@project) : project_path(@project)
  end
end
