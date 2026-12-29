module Dashboards
  # Le tableau de bord d'un MEMBRE (`pages/dashboard`, issue #323) : ce qui le
  # concerne, et rien d'autre. AUCUN MONTANT. Un bloc vide ne disparaît pas : il
  # dit son vide.
  class PageProps
    MOMENTS = %w[matin midi gouter soir].freeze

    def initialize(view:, user:, human:, today: Date.current)
      @view = view
      @user = user
      @human = human
      @today = today
    end

    # `work` : `Dashboards::Work`, nil pour un compte sans membre.
    def to_h(work)
      base = {
        human: human && { id: human.id, name: human.name },
        members: Human.order(:name).map { |member| { value: member.id.to_s, label: member.name } },
        notifications: notifications,
        urls: { new_expense_report: note_url("expenses"), new_mileage_report: note_url("mileage"), notifications: view.notifications_path,
                read_all: view.read_all_notifications_path }
      }
      work ? base.merge(member_blocks(work)) : base
    end

    private

    attr_reader :view, :user, :human, :today

    def member_blocks(work)
      {
        kitchen: {
          pending: work.kitchen_pending.map { |order| meal(order).merge(answers(order)) },
          days: work.kitchen_upcoming.group_by(&:date).map do |date, orders|
            { label: day(date), covers: orders.sum { |order| order.people.to_i }, orders: orders.sort_by { |order| MOMENTS.index(order.moment) || MOMENTS.size }.map { |order| meal(order) } }
          end,
          unconfirmed: work.kitchen_unconfirmed.map { |order| meal(order).merge(since: "depuis le #{long(order.created_at.to_date)}") },
          url: view.kitchen_orders_path(responsible_human_id: human.id)
        },
        # Les écrans des Sourciers : nil pour les autres rôles.
        collective: (collective(work) if view.section_readable?(:full)),
        tasks: work.tasks.map { |task| task_row(task) },
        # nil sur le tableau de bord de quelqu'un d'autre : ses remboursements
        # ne regardent que lui (Michael 2026-12-09).
        expense_reports: expense_reports(work)
      }
    end

    # --- Cuisine ---------------------------------------------------------------

    def meal(order)
      order = order.decorate
      stay = order.object.stay
      {
        id: order.id,
        title: [order.moment_label, order.label.sub(/\s*\(.*\)\z/, "")].compact_blank.uniq.join(" · "),
        client: order.client_label,
        people: order.people_label,
        date: order.object.date ? day(order.object.date) : "Date à fixer",
        notes: order.notes_short,
        trio: order.object.trio_discounted?,
        stay: stay.present?,
        url: stay ? view.stay_path(stay) : view.kitchen_orders_path(responsible_human_id: human.id)
      }
    end

    # Les gestes de la page Cuisine, à qui peut y écrire.
    def answers(order)
      writable = view.section_writable?(:full)
      { accept_url: (view.accept_kitchen_order_path(order) if writable), refuse_url: (view.new_refusal_kitchen_order_path(order) if writable) }
    end

    # --- Dans le collectif -----------------------------------------------------

    def collective(work)
      planned = work.cycle_actions.sum { |action| action.hours.to_f } if work.cycle
      {
        cycle: work.cycle && {
          name: work.cycle.name,
          hours: (hours(planned) if planned.positive?),
          actions: work.cycle_actions.map { |action| { id: action.id, title: action.label, detail: action_detail(action) } },
          delegated: work.delegated_actions.map { |action| { id: action.id, title: action.label, detail: "confiée par #{action.human&.name}" } }
        },
        member_url: view.organisation_member_path(human),
        gathering_actions: work.gathering_actions.map do |action|
          gathering_link(action.gathering).merge(id: action.id, title: action.label,
                                                 toggle_url: view.toggle_completed_gathering_gathering_action_path(action.gathering, action))
        end,
        points: work.carried_agenda_items.map { |item| gathering_link(item.gathering).merge(id: item.id, title: item.title) },
        roles: work.upcoming_roles.map { |human_role| role(human_role) }
      }
    end

    def action_detail(action)
      amount = if action.multiple? then "#{action.completed_occurrences} fois sur #{action.occurrences}"
               elsif action.hours.to_f.positive? then hours(action.hours)
               end
      [action.decorate.category_label, amount].compact.join(" · ")
    end

    def gathering_link(gathering) = { gathering: GatheringDecorator.new(gathering).display_name, gathering_url: view.gathering_path(gathering) }

    def role(human_role)
      { id: human_role.id, date: human_role.date == today ? "Aujourd’hui" : view.l(human_role.date, format: "%A %-d %B").upcase_first,
        name: [human_role.role&.name, ("en renfort" if human_role.backup?)].compact.join(", "), phone: human_role.phone_holder? }
    end

    # --- Le reste --------------------------------------------------------------

    def task_row(task)
      late = task.due_date && task.due_date < today
      { id: task.id, title: task.name, url: view.task_path(task), detail: task.project&.name,
        due: (task.due_date && "#{late ? 'En retard, prévue le' : 'Pour le'} #{long(task.due_date)}"), late: late || false }
    end

    def expense_reports(work)
      return if work.expense_reports.nil?

      {
        open_count: work.open_expense_reports_count,
        url: view.my_expense_reports_path,
        reports: work.expense_reports.map do |report|
          report = report.decorate
          { id: report.id, title: report.title, url: view.my_expense_report_path(report.object),
            detail: [("remise le #{long(report.submitted_on)}" if report.submitted_on), report.lines_summary].compact.join(" · "),
            status: { kind: report.status_shape.to_s, label: report.status_label } }
        end
      }
    end

    # Celles du COMPTE CONNECTÉ, jamais du membre regardé (Michael 2026-09-20).
    def notifications
      scope = user.notifications
      { unread: scope.unread.count,
        latest: scope.newest_first.limit(10).map do |notification|
          { id: notification.id, title: notification.title, body: notification.body.presence, read: notification.read?,
            at: "il y a #{view.time_ago_in_words(notification.created_at)}", url: view.notification_path(notification) }
        end }
    end

    def note_url(kind)
      view.new_finance_expense_report_path(kind: kind, human_id: human&.id) if view.section_writable?(:accounts)
    end

    def hours(number) = "#{view.number_with_precision(number, precision: 1, separator: ',', strip_insignificant_zeros: true)} h"
    def day(date) = view.l(date, format: date.year == today.year ? "%A %-d %B" : "%A %-d %B %Y").upcase_first
    def long(date) = view.l(date, format: date.year == today.year ? "%-d %B" : "%-d %B %Y")
  end
end
