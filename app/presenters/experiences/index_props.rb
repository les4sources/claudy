module Experiences
  # La liste des activités et les créneaux du mois (`experiences/index`).
  # `human_id` : un porteur restreint n'y voit que les siennes.
  class IndexProps
    def initialize(month:, human_id:, can_edit:, view:)
      @calendar = GlobalMonthCalendar.new(month: month, human_id: human_id)
      @scope = human_id ? Experience.carried_by(human_id) : Experience.all
      @can_edit = can_edit
      @view = view
    end

    def to_h
      {
        calendar: calendar_props,
        experiences: experiences,
        new_url: (view.new_experience_path if can_edit)
      }
    end

    private

    attr_reader :calendar, :scope, :can_edit, :view

    def calendar_props
      {
        **MonthNavigation.new(calendar.month, view: view) { |params| view.experiences_path(params) }.to_h,
        days: calendar.days.map { |day| MonthNavigation.day(day, view: view) },
        # Un nombre de créneaux par jour, dans l'ordre des jours.
        rows: calendar.rows.map do |experience, counts|
          { id: experience.id, name: experience.name, url: view.experience_path(experience),
            counts: calendar.days.map { |day| counts[day] } }
        end
      }
    end

    def experiences
      ExperienceDecorator.decorate_collection(scope.includes(:human, :experience_carriers).order(name: :asc)).map do |experience|
        {
          id: experience.id,
          name: experience.name,
          url: view.experience_path(experience),
          photo_url: (experience.photo_url(:thumb) if experience.photo?),
          upcoming_slots: upcoming_slots.fetch(experience.id, 0),
          carriers: experience.carrier_names,
          fixed_price_cents: experience.fixed_price_cents,
          price_cents: experience.price_cents,
          minimum_price_cents: experience.minimum_price_cents.to_i.positive? ? experience.minimum_price_cents : nil,
          participants: experience.participants,
          duration: experience.duration_hours || experience.duration
        }
      end
    end

    # Créneaux à venir par activité, en une requête.
    def upcoming_slots
      @upcoming_slots ||= ExperienceAvailability.where(experience_id: scope.select(:id))
                                                .where("available_on >= ?", Date.current)
                                                .group(:experience_id).count
    end
  end
end
