module Projects
  # « Faire le point ».
  class PointsController < BaseController
    def create
      point = @project.points.build(author: current_user, body: params.dig(:point, :body))
      return redirect_to(back, notice: "Le point est partagé.") if point.save

      refuse_to(back, point, "Le point n’a pas pu être partagé.")
    end
  end
end
