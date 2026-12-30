module Projects
  # « En parler au prochain rassemblement » : un point à l'ordre du jour, qui
  # renvoie à la discussion.
  class PutOnAgenda < ServiceBase
    LOOK_AHEAD = 30

    # Le prochain rassemblement à ordre du jour où ce projet a sa place :
    # celui de tout le collectif, ou de son pôle.
    def self.next_gathering(project)
      Gathering.meetings.where("starts_at > ?", Time.current).order(:starts_at).includes(:gathering_category, :teams).limit(LOOK_AHEAD).detect do |gathering|
        gathering.shows?(:agenda) && (gathering.transversal? || gathering.teams.map(&:id).include?(project.team_id))
      end
    end

    attr_reader :gathering

    def initialize(topic:, human:, url:)
      @topic = topic
      @human = human
      @url = url
    end

    def run = catch_error { run! }

    def run!
      raise ServiceError, "Cette discussion est déjà à l’ordre du jour." if @topic.agenda_item

      @gathering = self.class.next_gathering(@topic.project)
      raise ServiceError, "Aucun rassemblement à venir n’a d’ordre du jour : ajoutes-en un à l’agenda." if gathering.nil?

      link = ActionController::Base.helpers.link_to("Lire la discussion", @url)
      AgendaItem.transaction do
        item = gathering.agenda_items.create!(author: @human, carrier: @human, title: @topic.title, list: :triage,
                                              description: "<p>#{ERB::Util.html_escape("Projet « #{@topic.project.name} ».")} #{link}</p>")
        @topic.update!(agenda_item: item)
      end
      true
    end
  end
end
