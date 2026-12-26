module Cycles
  # L'accueil des Cycles : la charge de chacun sur le cycle de référence, la
  # plus lourde en tête, et celle du collectif.
  class Home
    include CycleLoadHelper

    MemberRow = Data.define(:human, :engaged, :available, :percent, :state, :pace) do
      def pace_over? = pace > CycleLoadHelper::WEEKLY_CAPACITY
    end

    UPCOMING_LIMIT = 3
    DECISIONS_LIMIT = 4

    def initialize(today: Date.current)
      @today = today
    end

    def cycle = @cycle ||= Cycle.reference_for(today)

    def members
      @members ||= Human.cycle_active.roles_enabled.order(:name).map { |human| row(human) }
                        .sort_by.with_index { |member, index| [-member.percent, -member.engaged, index] }
    end

    def engaged = members.sum(&:engaged)
    def available = members.sum(&:available)
    def overloaded_count = members.count { |member| member.state == :overload }
    def idle_count = members.count { |member| member.state == :idle }

    def upcoming_cycles = Cycle.where("start_date > ?", today).order(:start_date).limit(UPCOMING_LIMIT)
    def next_gathering = Gathering.meetings.upcoming.includes(:gathering_category).first
    def previous_gathering = Gathering.meetings.past.includes(:gathering_category).first
    def recent_decisions = Decision.recent.limit(DECISIONS_LIMIT)

    private

    attr_reader :today

    def row(human)
      engaged = hours_by_human.fetch(human.id, 0).to_f
      load = cycle_load_for(engaged: engaged, cycle: cycle)
      MemberRow.new(human: human, engaged: engaged, available: load[:available], percent: load[:pct], state: load[:state],
                    pace: cycle_weekly_pace(engaged: engaged, cycle: cycle))
    end

    def hours_by_human
      @hours_by_human ||= cycle ? cycle.cycle_actions.live.active.engaged.group(:human_id).sum(:hours) : {}
    end
  end
end
