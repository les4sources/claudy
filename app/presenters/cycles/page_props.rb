# frozen_string_literal: true

module Cycles
  # Les cycles eux-mêmes : la liste, le formulaire, le bilan et la clôture.
  class PageProps
    include Rows

    DEFAULT_OUTCOMES = { "rituelle" => "recréée dans le suivant", "reportee" => "passera au suivant" }.freeze

    def initialize(view:, today: Date.current)
      @view = view
      @today = today
    end

    def index(cycles)
      {
        cycles: cycles.map do |cycle|
          cycle_ref(cycle).merge(start_date: long_date(cycle.start_date), end_date: long_date(cycle.end_date), edit_url: view.edit_cycle_path(cycle))
        end,
        urls: { home: view.organisation_path, new: view.new_cycle_path }
      }
    end

    def form(cycle)
      {
        cycle: { name: cycle.name.to_s, start_date: cycle.start_date&.iso8601.to_s, end_date: cycle.end_date&.iso8601.to_s },
        urls: { home: view.organisation_path, index: view.cycles_path, show: (view.cycle_path(cycle) if cycle.persisted?),
                submit: cycle.persisted? ? view.cycle_path(cycle) : view.cycles_path }
      }
    end

    # Le bilan : ce que chaque membre a fait, reporté, abandonné.
    def show(cycle)
      reports = MemberReport.for_cycle(cycle)
      hours = reports.map { |report| report_hours(report) }
      {
        cycle: cycle_ref(cycle),
        closed_on: (long_date(cycle.closed_at.to_date) if cycle.closed?),
        previous_cycle: cycle_ref(cycle.previous_cycle),
        next_cycle: cycle_ref(cycle.next_cycle),
        totals: %i[planned done deferred dropped pending].index_with { |key| hours.sum { |row| row[key] } },
        members: reports.zip(hours).map { |report, row| member_report(report, row, cycle) },
        urls: { home: view.organisation_path, index: view.cycles_path, edit: view.edit_cycle_path(cycle), new: view.new_cycle_path }
      }
    end

    # Le tri de ce qui reste, avant de fermer le cycle.
    def closing(cycle)
      reports = MemberReport.for_cycle(cycle).reject(&:empty?)
      live = cycle.cycle_actions.live
      {
        cycle: cycle_ref(cycle),
        next_cycle: cycle_ref(cycle.next_cycle),
        rituals_count: live.rituelle.count,
        waiting_count: live.reportee.where(completed: false).count,
        pending_count: reports.sum { |report| report.pending_actions.size },
        members: reports.map { |report| member_closing(report) },
        urls: { home: view.organisation_path, new: view.new_cycle_path, close: view.close_cycle_path(cycle) }
      }
    end

    private

    attr_reader :view, :today

    def member_report(report, hours, cycle)
      {
        id: report.human.id,
        person: AvatarProps.for(report.human),
        url: member_url(report.human, cycle),
        actions_count: report.actions.size,
        hours: hours,
        done_percent: (report.completion_ratio * 100).round,
        targets: target_rows(report.targets),
        done: report.done_actions.map { |action| action_row(action) },
        deferred: report.deferred_actions.map { |action| action_row(action) },
        dropped: report.dropped_actions.map { |action| action_row(action) },
        pending: report.pending_actions.map { |action| action_row(action) }
      }
    end

    def member_closing(report)
      {
        id: report.human.id,
        person: AvatarProps.for(report.human),
        done_count: report.done_actions.size,
        settled_count: report.deferred_actions.size + report.dropped_actions.size,
        targets: target_rows(report.targets),
        pending: report.pending_actions.map do |action|
          action_row(action).merge(default_outcome: DEFAULT_OUTCOMES.fetch(action.category, "sera archivée"), settle_url: view.settle_cycle_action_path(action))
        end
      }
    end
  end
end
