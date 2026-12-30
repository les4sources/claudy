module Events
  # Duplication d'un événement — même parti pris que `Stays::DuplicateService` :
  # rien n'est écrit en base. Le service renvoie un `Event` NEUF, prérempli
  # depuis la source, destiné au formulaire de création. L'éditrice choisit les
  # nouvelles dates et enregistre : c'est la création normale qui persiste.
  #
  # Pourquoi pas un clone immédiat : un événement sans dates ferait planter les
  # vues et le calendrier (`starts_at.to_date`), et un clone aux mêmes dates
  # n'aurait aucun sens pour une pizza party mensuelle.
  #
  # COPIÉ : titre, résumé, description publique, catégorie, lieu, prix, lien
  # d'inscription, vidéo, heures de début et de fin, notes internes, pôle, part
  # des organisateurs, organisateurs et leur poids (Michael, 2026-12-30) ;
  # l'image est reprise à la création (`duplicate_of_id`, voir
  # `Events::CreateService`). EXCLU : dates, slug, publication, participants et
  # ventes (ils appartiennent à l'édition passée).
  class DuplicateService
    attr_reader :source

    def initialize(event:)
      @source = event
    end

    def call
      copy = Event.new(
        name: source.name,
        summary: source.summary,
        location: source.location,
        price_text: source.price_text,
        url: source.url,
        video_url: source.video_url,
        event_category_id: source.event_category_id,
        team: source.team,
        organizer_share_percent: source.organizer_share_percent,
        starts_at_time: hour(source.starts_at),
        ends_at_time: hour(source.ends_at),
        duplicate_of_id: source.id
      )
      copy.public_description = source.public_description.body if source.public_description.present?
      copy.notes = source.notes.body if source.notes.present?
      copy_organizers(copy)
      copy
    end

    private

    # « Toute la journée » : pas d'heure à reprendre.
    def hour(time) = (time&.strftime("%H:%M") unless source.all_day?)

    # `human` est vide pour une personne devenue inactive : le formulaire ne la
    # propose plus, la copie ne la reprend pas.
    def copy_organizers(copy)
      source.event_organizers.includes(:human).select(&:human).each do |organizer|
        copy.event_organizers.build(human: organizer.human, weight: organizer.weight)
      end
    end
  end
end
