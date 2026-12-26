# frozen_string_literal: true

module Cycles
  # Ce que tous les écrans des Cycles montrent pareil : un cycle, une action,
  # le bilan d'un membre.
  module Rows
    CATEGORIES = {
      "rituelle" => { tone: :blue, plural: "Rituelles" },
      "ponctuelle" => { tone: :neutral, plural: "Ponctuelles" },
      "reportee" => { tone: :yellow, plural: "Reportées", hint: "En attente : hors du compte d’heures" },
      "deleguee" => { tone: :teal, plural: "Déléguées", hint: "Vers un membre en particulier" },
      "demandee" => { tone: :red, plural: "Demandées", hint: "Au collectif" },
      "invitee" => { tone: :green, plural: "Invitées" }
    }.freeze

    CYCLE_STATUS = {
      closed: { kind: :ok, label: "Clos" },
      current: { kind: :pre, label: "En cours" },
      future: { kind: :wait, label: "À venir" },
      past: { kind: :todo, label: "Terminé, à clôturer" }
    }.freeze

    private

    def cycle_ref(cycle)
      return unless cycle

      { id: cycle.id, name: cycle.name, url: view.cycle_path(cycle), status: CYCLE_STATUS.fetch(cycle_state(cycle)),
        dates: "Du #{long_date(cycle.start_date)} au #{long_date(cycle.end_date)}", duration: CycleDecorator.new(cycle).duration_in_weeks,
        closing_url: (view.closing_cycle_path(cycle) if cycle.open?) }
    end

    def cycle_state(cycle)
      return :closed if cycle.closed?
      return :current if cycle.current?(today)

      cycle.future?(today) ? :future : :past
    end

    def action_row(action)
      {
        id: action.id,
        label: action.label,
        category: category(action.category),
        completed: action.completed?,
        hours: action.hours.to_f,
        unit_hours: action.unit_hours&.to_f,
        occurrences: action.occurrences,
        completed_occurrences: action.completed_occurrences,
        deferral_count: action.deferral_count
      }
    end

    def category(name) = { value: name, label: CycleActionDecorator::CATEGORY_STYLES.dig(name, :label), tone: CATEGORIES.fetch(name)[:tone] }
    def category_options = CATEGORIES.keys.map { |name| category(name).slice(:value, :label) }

    def report_hours(report)
      { planned: report.planned_hours, done: report.done_hours, deferred: report.deferred_hours,
        dropped: report.dropped_hours, pending: report.pending_hours }
    end

    def target_rows(targets)
      targets.map { |target| { id: target.id, label: target.label, achieved: target.achieved?, url: view.cycle_target_path(target) } }
    end

    def long_date(date) = view.l(date, format: "%-d %B %Y")
    def member_url(human, cycle = nil) = view.organisation_member_path(human.id, { cycle_id: cycle&.id }.compact)
  end
end
