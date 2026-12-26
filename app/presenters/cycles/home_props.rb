# frozen_string_literal: true

module Cycles
  # L'accueil des Cycles (`organisation/index`), à partir de `Cycles::Home`.
  class HomeProps
    include Rows

    AGENDA_LIMIT = 5

    def initialize(view:, home:, today: Date.current)
      @view = view
      @home = home
      @today = today
    end

    def to_h
      {
        cycle: current_cycle(home.cycle),
        team: { engaged: home.engaged, available: home.available, member_count: home.members.size,
                overloaded_count: home.overloaded_count, idle_count: home.idle_count },
        members: home.members.map do |member|
          { id: member.human.id, person: AvatarProps.for(member.human), url: member_url(member.human), engaged: member.engaged,
            available: member.available, percent: member.percent, state: member.state, pace: member.pace, pace_over: member.pace_over? }
        end,
        next_gathering: next_gathering(home.next_gathering),
        previous_gathering: gathering_ref(home.previous_gathering),
        decisions: home.recent_decisions.map do |decision|
          { id: decision.id, title: decision.title, summary: decision.summary.presence, on: long_date(decision.taken_at.to_date), url: view.decision_path(decision) }
        end,
        upcoming_cycles: home.upcoming_cycles.map { |cycle| cycle_ref(cycle).merge(days_until: (cycle.start_date - today).to_i) },
        urls: { cycles: view.cycles_path, new_cycle: view.new_cycle_path, humans: view.humans_path, agenda: view.sourciers_agenda_path,
                decisions: view.organisation_decisions_path, new_decision: view.new_decision_path }
      }
    end

    private

    attr_reader :view, :home, :today

    def current_cycle(cycle) = cycle && cycle_ref(cycle).merge(days_left: (cycle.end_date - today).to_i)

    def gathering_ref(gathering)
      return unless gathering

      decorated = GatheringDecorator.new(gathering)
      { name: decorated.display_name, when: decorated.date_range, url: view.gathering_path(gathering) }
    end

    # L'ordre du jour, seulement si ce type de rassemblement en a un.
    def next_gathering(gathering)
      return unless gathering

      gathering_ref(gathering).merge(
        location: gathering.location.presence,
        days_until: (gathering.starts_at.to_date - today).to_i,
        agenda: (agenda(gathering) if gathering.shows?(:agenda))
      )
    end

    def agenda(gathering)
      points = gathering.agenda_items.ordered.to_a
      { points: points.first(AGENDA_LIMIT).map { |item| { id: item.id, title: item.title, done: item.completed? } },
        total_count: points.size, done_count: points.count(&:completed?), create_url: view.gathering_agenda_items_path(gathering) }
    end
  end
end
