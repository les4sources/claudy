# frozen_string_literal: true

module Cycles
  # La page d'un membre sur un cycle (`organisation/member`) et ses archives.
  class MemberProps
    include Rows

    OUTCOMES = {
      "done" => { kind: :ok, label: "Faite" },
      "deferred" => { kind: :pre, label: "Passée au suivant" },
      "dropped" => { kind: :off, label: "Abandonnée" }
    }.freeze

    def initialize(view:, human:, today: Date.current)
      @view = view
      @human = human
      @today = today
    end

    def show(cycle)
      base = {
        human: { id: human.id, name: human.name },
        cycle: cycle_ref(cycle),
        gathering_actions: human.gathering_actions.includes(gathering: :gathering_category).order(:completed, created_at: :desc).map { |action| gathering_action(action) },
        archives_count: human.cycle_actions.archived.count,
        urls: { home: view.organisation_path, archives: view.organisation_member_archives_path(human.id), new_cycle: view.new_cycle_path,
                actions: view.cycle_actions_path, reorder: view.reorder_cycle_actions_path, archive_completed: view.archive_completed_cycle_actions_path,
                targets: view.cycle_targets_path }
      }
      cycle ? base.merge(on_cycle(cycle)) : base
    end

    def archives(actions, filters:)
      all = human.cycle_actions.archived
      {
        human: { id: human.id, name: human.name },
        actions: actions.map { |action| archived_row(action) },
        filters: filters,
        categories: category_options,
        cycles: Cycle.where(id: all.select(:cycle_id)).order(start_date: :desc).map { |cycle| { value: cycle.id.to_s, label: cycle.name } },
        archives_count: all.count,
        total: actions.total_entries,
        page: actions.current_page,
        pages: actions.total_pages,
        per_page: actions.per_page,
        urls: { home: view.organisation_path, member: member_url(human), index: view.organisation_member_archives_path(human.id) }
      }
    end

    private

    attr_reader :view, :human, :today

    def on_cycle(cycle)
      actions = human.cycle_actions.for_cycle(cycle).live.ordered.includes(:team, copy_in_next_cycle: :cycle).to_a
      {
        readonly: cycle.closed?,
        closed_on: (long_date(cycle.closed_at.to_date) if cycle.closed?),
        previous_cycle: neighbour(cycle.previous_cycle),
        next_cycle: neighbour(cycle.next_cycle),
        load: (load_props(MemberLoad.new(human: human, cycle: cycle, today: today, actions: actions)) unless cycle.closed?),
        report: (report_hours(MemberReport.new(human: human, cycle: cycle)) if cycle.closed?),
        targets: target_rows(human.cycle_targets.for_cycle(cycle).ordered),
        groups: groups(actions),
        settled: SettledActions.for(human: human, cycle: cycle).map { |action| settled_row(action) },
        requests: requests(cycle),
        categories: category_options,
        teams: Team.ordered.map { |team| { value: team.id.to_s, label: team.name } }
      }
    end

    def neighbour(cycle) = cycle && { name: cycle.name, url: member_url(human, cycle) }

    def load_props(load)
      {
        engaged: load.engaged_hours, actual: load.actual_hours, available: load.available_hours, percent: load.percent, state: load.state,
        rituals: load.ritual_hours, one_offs: load.one_off_hours, others: load.other_hours,
        economic: load.economic_hours, economic_actual: load.economic_actual_hours,
        week_number: load.week_number, weeks_total: load.weeks_total, weeks_left: load.weeks_left,
        weekly_pace: load.weekly_pace, pace_over: load.pace_over?
      }
    end

    def groups(actions)
      by_category = actions.group_by(&:category)
      CATEGORIES.map do |name, style|
        { category: name, label: style[:plural], hint: style[:hint], actions: by_category.fetch(name, []).map { |action| live_row(action) } }
      end
    end

    def live_row(action)
      action_row(action).merge(
        url: view.cycle_action_path(action),
        actual_hours: action.actual_hours.to_f,
        economic: action.economic?,
        team: (action.team.name if action.team),
        team_id: action.team_id.to_s,
        copied_to: action.copy_in_next_cycle&.cycle&.name
      )
    end

    # Archivée depuis la liste, elle peut y revenir ; passée au suivant, aussi.
    def settled_row(action)
      back = if action.outcome_deferred? then { label: "Ramener", url: view.undo_defer_next_cycle_action_path(action) }
             elsif action.archived? then { label: "Remettre", url: view.unarchive_cycle_action_path(action) }
             end
      action_row(action).merge(outcome: OUTCOMES.fetch(action.outcome), moved_to: action.deferred_to&.cycle&.name, done: action.outcome_done?, back: back)
    end

    def archived_row(action)
      action_row(action).merge(url: view.cycle_action_path(action), cycle: action.cycle&.name, archived_on: long_date(action.archived_at.to_date),
                               frozen: action.cycle&.closed?)
    end

    def gathering_action(action)
      gathering = action.gathering
      { id: action.id, label: action.label, completed: action.completed?, toggle_url: view.toggle_completed_gathering_gathering_action_path(gathering, action),
        gathering: GatheringDecorator.new(gathering).display_name, gathering_url: view.gathering_path(gathering) }
    end

    # Ce que les autres membres demandent au collectif.
    def requests(cycle)
      actions = CycleAction.for_cycle(cycle).demandee.live.active.where.not(human_id: human.id).includes(:human)
      actions.group_by(&:human).compact.map do |requester, asked|
        { person: AvatarProps.for(requester), actions: asked.map { |action| { id: action.id, label: action.label, hours: action.hours.to_f } } }
      end
    end
  end
end
