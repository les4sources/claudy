module Projects
  # Les discussions d'un projet. Leurs messages passent par `CommentsController`.
  class TopicsController < BaseController
    before_action :set_topic, except: :create

    def create
      service = StartTopic.new(project: @project, author: current_user)
      if service.run(params.require(:topic).permit(:title, :body, :task_id))
        redirect_to topic_place(service.topic)
      else
        refuse_to back, service.topic, service.error_message
      end
    end

    def update
      return redirect_to(topic_place(@topic)) if @topic.update(params.require(:topic).permit(:title))

      refuse_to topic_place(@topic), @topic, "La discussion n’a pas pu être renommée."
    end

    def destroy
      @topic.soft_delete!(validate: false)
      redirect_to project_path(@project, vue: "discussions"), notice: "La discussion « #{@topic.title} » est supprimée."
    end

    def task
      service = MessageToTask.new(comment: @topic.comments.find(params[:comment_id]), project: @project)
      if service.run
        redirect_to topic_place(@topic), notice: "C’est dans les tâches : « #{service.task.name} »."
      else
        redirect_to topic_place(@topic), alert: service.task&.errors&.map(&:message)&.first || service.error_message
      end
    end

    def decision
      service = RecordDecision.new(topic: @topic, human: current_human)
      if service.run(params.dig(:decision, :text))
        redirect_to topic_place(@topic), notice: "La décision est notée, ici et au registre."
      else
        redirect_to topic_place(@topic), alert: service.error_message
      end
    end

    def agenda
      service = PutOnAgenda.new(topic: @topic, human: current_human, url: topic_place(@topic))
      if service.run
        redirect_to topic_place(@topic), notice: "C’est à l’ordre du jour : #{Gatherings::Moment.new(service.gathering).label.downcase_first}."
      else
        redirect_to topic_place(@topic), alert: service.error_message
      end
    end

    private

    def set_topic
      @topic = @project.topics.find(params[:id])
    end
  end
end
