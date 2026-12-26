module Experiences
  # Le formulaire d'une activité (`experiences/new`, `experiences/edit`).
  class FormProps
    def initialize(experience:, view:)
      @experience = experience
      @view = view
    end

    def to_h
      {
        experience: fields,
        published_path: (experience.public_path if experience.published?),
        people: people,
        teams: Team.ordered.map { |team| { value: team.id.to_s, label: team.name } },
        general_hourly_cents: Pricing::Catalog.activity_carrier_hourly_cents,
        editor: { direct_upload_url: view.rails_direct_uploads_url,
                  blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") },
        urls: { submit: experience.persisted? ? view.experience_path(experience) : view.experiences_path,
                back: experience.persisted? ? view.experience_path(experience) : view.experiences_path,
                index: view.experiences_path }
      }
    end

    private

    attr_reader :experience, :view

    def fields
      {
        id: experience.id,
        name: experience.name.to_s,
        summary: experience.summary.to_s,
        description_html: experience.description.body&.to_html.to_s,
        photo_url: (experience.photo_url(:thumb) if experience.photo?),
        fixed_price_cents: experience.fixed_price_cents,
        price_cents: experience.price_cents,
        minimum_price_cents: experience.minimum_price_cents,
        min_participants: experience.min_participants.to_s,
        max_participants: experience.max_participants.to_s,
        duration: experience.duration.to_s,
        duration_hours: experience.duration_hours&.to_d&.to_s("F")&.sub(/\.0+\z/, "")&.tr(".", ",").to_s,
        team_id: experience.team_id.to_s,
        carrier_hourly_rate_cents: experience.carrier_hourly_rate_cents,
        carrier_human_ids: experience.carrier_human_ids,
        slug: experience.persisted? && !experience.published? ? experience.suggested_slug.to_s : experience.slug.to_s
      }
    end

    # Seules les personnes avec une adresse email : un compte d'accès leur est
    # créé pour gérer leurs disponibilités.
    def people
      (Human.with_email.to_a + experience.carrier_people).compact.uniq.sort_by { |human| human.name.to_s }
                                                         .map { |human| AvatarProps.for(human).merge(id: human.id, account: human.account?) }
    end
  end
end
