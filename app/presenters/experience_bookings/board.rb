module ExperienceBookings
  # Les activités réservées, nouvelle interface (Michael, 2026-12-22) : une carte
  # par activité, l'à venir et le passé dans deux onglets. Une activité du jour
  # est encore à venir. `scope` est déjà cloisonné (`ExperienceBooking.for_user`).
  class Board
    PAST = "passees".freeze
    INCLUDES = [:performed_by, { experience_availability: { experience: %i[human experience_carriers] }, stay: :customer }].freeze

    def initialize(scope:, view: nil)
      @scope = scope
      @past = view == PAST
    end

    def past? = @past

    # Annulées et refusées restent listées, avec leur statut, sans être comptées
    # comme à venir.
    def upcoming_count = @upcoming_count ||= upcoming.active.count
    def past_count = @past_count ||= past.count
    def pending_count = @pending_count ||= upcoming.pending.count
    def past_pending_count = @past_pending_count ||= past.pending.count

    # [[activité, [réservations]], …] : la prochaine date d'abord dans l'à venir,
    # la plus récente d'abord dans le passé.
    def groups
      @groups ||= begin
        rows = (past? ? past : upcoming).includes(*INCLUDES).to_a.sort_by do |booking|
          slot = booking.experience_availability
          [slot.available_on, slot.starts_at.to_s, booking.id]
        end
        rows.reverse! if past?
        rows.group_by(&:experience).to_a
      end
    end

    private

    def upcoming = dated(Date.current..)
    def past = dated(...Date.current)

    def dated(range)
      @scope.joins(:experience_availability).where(experience_availabilities: { available_on: range })
    end
  end
end
