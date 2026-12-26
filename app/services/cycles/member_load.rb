module Cycles
  # La charge d'un membre sur un cycle encore ouvert : ce qu'il a engagé face à
  # ce qu'il peut donner (16 h par semaine).
  #
  # Une activité ÉCONOMIQUE rapporte : elle ne mange pas le budget d'heures et
  # se compte à part (epic #330, phase 1). Une action REPORTÉE est dans le sas,
  # pas engagée. Les heures RÉELLES (phase 2) se lisent à côté de l'estimé, qui
  # reste seul à faire le ratio. Une action répétée apporte ses occurrences
  # faites (issue #338).
  class MemberLoad
    include CycleLoadHelper

    attr_reader :cycle

    def initialize(human:, cycle:, today: Date.current, actions: nil)
      @cycle = cycle
      @today = today
      @actions = (actions || human.cycle_actions.for_cycle(cycle).live.to_a).reject(&:reportee?)
    end

    def engaged_hours = sum(remaining, :hours)
    def actual_hours = sum(budgeted, :actual_hours)
    def available_hours = load[:available]
    def percent = load[:pct]
    def state = load[:state]

    def ritual_hours = sum(remaining.select(&:rituelle?), :hours)
    def one_off_hours = sum(remaining.select(&:ponctuelle?), :hours)
    def other_hours = [engaged_hours - ritual_hours - one_off_hours, 0].max

    def economic_hours = sum(economic.reject(&:completed?), :hours)
    def economic_actual_hours = sum(economic, :actual_hours)

    def weeks_total = cycle.weeks_total.ceil
    def week_number = (elapsed_days / 7.0).ceil
    def weeks_left = (remaining_days / 7.0).ceil

    # Ce qu'il faut tenir par semaine pour tout finir ; rien une fois le cycle fini.
    def weekly_pace
      return if remaining_days.zero?

      [engaged_hours - sum(budgeted, :completed_hours), 0].max / (remaining_days / 7.0)
    end

    def pace_over? = weekly_pace.to_f > WEEKLY_CAPACITY

    private

    attr_reader :today

    def budgeted = @budgeted ||= @actions.reject(&:economic?)
    def economic = @economic ||= @actions.select(&:economic?)
    def remaining = @remaining ||= budgeted.reject(&:completed?)
    def load = @load ||= cycle_load_for(engaged: engaged_hours, cycle: cycle)
    def sum(actions, attribute) = actions.sum { |action| action.public_send(attribute).to_f }

    def total_days = (cycle.end_date - cycle.start_date).to_i + 1
    def elapsed_days = (today - cycle.start_date).to_i.clamp(0, total_days)
    def remaining_days = total_days - elapsed_days
  end
end
