# frozen_string_literal: true

module Today
  # Les données de l'écran « Aujourd'hui » en React
  # (app/frontend/pages/pages/today.tsx). `Today::Board` choisit et compte ; ici
  # on met en mots : libellés, dates, heures, adresses. AUCUN MONTANT, comme
  # dans `Board` (comptes partagés, tous rôles agenda).
  class PageProps
    ENTRY_KINDS = {
      arrival: %w[in Arrivée], departure: %w[out Départ], day: %w[room Journée], internal: ["room", "Sur place"],
      event: %w[star Événement], activity: %w[compass Activité]
    }.freeze

    MEAL_STATUSES = {
      "planned" => %w[ok Prévu], "to_validate" => ["todo", "À valider"],
      "inquiry" => ["wait", "Demande d’info"], "to_cover" => ["no", "À couvrir"]
    }.freeze

    def initialize(board:, view:)
      @board = board
      @view = view
    end

    def to_h
      {
        date_label: l(board.date, "%A %-d %B").upcase_first,
        phrase: board.phrase,
        figures: figures,
        entries: board.entries.map { |entry| entry_props(entry) },
        meals: board.meal_rows.map { |meal| meal_props(meal) },
        for_me: (for_me if board.human && !board.for_me_empty?),
        # nil = ce compte ne traite pas les demandes (pas de carte « À traiter »).
        todos: (board.todos.map { |todo| todo_props(todo) } if board.full_access?),
        roles: board.roles_today.map { |human_role| role_props(human_role) },
        my_roles: board.my_upcoming_roles.map { |human_role| my_role_props(human_role) },
        cycle: (cycle if board.human && board.cycle),
        urls: urls
      }
    end

    private

    attr_reader :board, :view

    def figures
      {
        arrivals: { value: board.arrivals.size,
                    sub: board.arrivals_people.positive? ? count(board.arrivals_people, "personne") : "personne" },
        departures: { value: board.departures.size, sub: board.departures.any? ? "avant 11h" : "aucun" },
        staying: { value: board.staying_tonight_people, sub: count(board.staying_tonight.size, "groupe") },
        dinner: { value: board.dinner_covers, sub: dinner_sub }
      }
    end

    def dinner_sub
      waiting = board.dinner_covers_to_validate
      return "dont #{waiting} à valider" if waiting.positive?

      board.dinner_covers.positive? ? "tous validés" : "pas de repas"
    end

    def entry_props(entry)
      icon, label = ENTRY_KINDS.fetch(entry.kind)
      {
        time: hour(entry.time), kind: label, icon: icon, title: entry.title, detail: entry.detail.presence,
        stay_url: (view.stay_path(entry.stay) if entry.stay), status: status(entry.status)
      }
    end

    def meal_props(meal)
      {
        moment: meal.moment_label || "—",
        title: [meal_name(meal), meal.client_label].join(" · "),
        detail: joined(covers(meal), meal.responsible_human&.name) || "personne ne s’en charge encore",
        status: status(MEAL_STATUSES[meal.board_status])
      }
    end

    # « Pour toi » (Michael 2026-10-24) : le tableau de bord du membre en
    # condensé. Ce qui attend SA réponse d'abord (`kitchen`), puis ce qu'il porte.
    def for_me
      {
        kitchen: board.my_kitchen_to_answer.map { |meal| kitchen_question(meal) },
        items: [next_service, *notifications, *agenda_items, gathering_actions, expense_reports, *tasks].compact
      }
    end

    def kitchen_question(meal)
      writable = view.section_writable?(:full)
      {
        id: meal.id,
        title: [meal.moment_label, meal_name(meal), meal.client_label].compact.uniq.join(" · "),
        detail: joined(meal.date ? l(meal.date, "%A %-d %B") : "date à fixer", covers(meal), "la cuisine attend ta réponse"),
        accept_url: (view.accept_kitchen_order_path(meal) if writable),
        refuse_url: (view.new_refusal_kitchen_order_path(meal) if writable)
      }
    end

    def next_service
      service = board.my_next_service
      return if service.nil?

      moment = " #{service.moment_label.downcase}" if service.moment_label
      item("chef", "Ton prochain service : #{l(service.date, '%A %-d')}#{moment}",
           joined(meal_name(service), service.client_label, covers(service)))
    end

    def notifications
      shown = board.my_unread_notifications
      others = board.my_unread_count - shown.size
      rows = shown.map do |notification|
        item("bell", notification.title, "il y a #{view.time_ago_in_words(notification.created_at)}", view.notification_path(notification))
      end
      return rows unless others.positive?

      rows << item("bell", others == 1 ? "1 autre notification non lue" : "#{others} autres notifications non lues",
                   nil, view.notifications_path)
    end

    def agenda_items
      board.my_agenda_items.map do |point|
        item("users", point.title, "tu portes ce point · #{GatheringDecorator.new(point.gathering).display_name}",
             view.gathering_path(point.gathering))
      end
    end

    def gathering_actions
      number = board.my_gathering_actions_count
      return unless number.positive?

      item("check", "#{number} #{number == 1 ? 'action' : 'actions'} de rassemblement à faire", nil, view.dashboard_path)
    end

    def expense_reports
      number = board.my_open_expense_reports_count
      return unless number.positive?

      recorded, processing = board.my_open_expense_reports.values_at("recorded", "processing").map(&:to_i)
      item("receipt", number == 1 ? "1 note de frais en cours" : "#{number} notes de frais en cours",
           joined(("#{recorded} pas encore vue#{'s' if recorded > 1} par la compta" if recorded.positive?),
                  ("#{processing} en attente de paiement" if processing.positive?)),
           view.my_expense_reports_path)
    end

    def tasks
      board.my_open_tasks.map do |task|
        due = task.due_date && "#{task.due_date < board.date ? 'en retard, prévue le' : 'pour le'} #{l(task.due_date, '%-d %B')}"
        item("folder", task.name, joined(task.project&.name, due),
             task.project ? view.project_path(task.project) : view.projects_path)
      end
    end

    def item(icon, title, detail = nil, href = nil) = { icon: icon, title: title, detail: detail, href: href }

    def todo_props(todo)
      route, params = todo[:path]
      { title: todo[:title], detail: todo[:detail], href: view.public_send("#{route}_path", params) }
    end

    def role_props(human_role)
      human = human_role.human
      {
        person: AvatarProps.for(human),
        detail: joined(human_role.role&.name, ("a le téléphone" if human_role.phone_holder?)),
        phone: (human.phone.presence if human && human_role.phone_holder?)
      }
    end

    def my_role_props(human_role)
      tomorrow = human_role.date == board.date + 1
      {
        person: AvatarProps.for(board.human, tone: "y"),
        title: tomorrow ? "Toi, demain" : "Toi, #{l(human_role.date, '%A %-d')}",
        detail: joined(human_role.role&.name, l(human_role.date, "%A %-d %B"))
      }
    end

    def cycle
      current, total = board.cycle_week
      {
        week: current && { current: current, total: total },
        actions: board.cycle_actions.map { |action| { id: action.id, title: action.label, detail: action_detail(action) } },
        delegated: board.delegated_actions.map do |action|
          { id: action.id, title: action.label, detail: "confiée par #{action.human&.name}" }
        end
      }
    end

    def action_detail(action)
      hours = view.number_with_precision(action.hours, precision: 1, separator: ",", strip_insignificant_zeros: true)
      joined(action.decorate.category_label.to_s.downcase,
             ("#{action.completed_occurrences} fois sur #{action.occurrences}" if action.occurrences.to_i > 1),
             ("#{hours} h" if action.hours.to_f.positive?))
    end

    # Une adresse nil = ce compte n'ouvre pas cet écran : le lien disparaît.
    def urls
      full = view.section_readable?(:full)
      {
        new_stay: (view.new_stay_path if view.section_writable?(:full)),
        new_expense_report: (view.new_finance_expense_report_path(kind: "expenses", human_id: board.human&.id) if view.section_writable?(:accounts)),
        agenda: view.root_path,
        kitchen: (view.kitchen_orders_path if full),
        dashboard: view.dashboard_path,
        planning: (view.human_roles_path if full),
        cycle: (view.organisation_path if full)
      }
    end

    # --- Mots ------------------------------------------------------------------

    def l(date, format) = I18n.l(date, format: format)
    def joined(*parts) = parts.compact_blank.join(" · ").presence
    def count(number, noun) = "#{number} #{noun}#{'s' if number > 1}"
    def covers(meal) = ("#{meal.people} couverts" if meal.people.to_i.positive?)

    # « Repas (soir) » : le moment est déjà dit à côté.
    def meal_name(meal) = meal.label.sub(/\s*\(.*\)\z/, "")
    def status(pair) = pair && { kind: pair[0].to_s, label: pair[1] }

    # « 16:00 » → « 16h », « 10:40 » → « 10h40 ».
    def hour(time)
      return if time.blank?

      hours, minutes = time.split(":")
      "#{hours.to_i}h#{minutes unless minutes == '00'}"
    end
  end
end
