module Dashboards
  # Ce qu'un membre porte en ce moment (issue #323) : ses demandes de cuisine,
  # ses actions, ses rôles, ses notes de frais.
  class Work
    # Les prochains rôles du jour : de quoi voir les semaines qui viennent.
    ROLES = 6
    # Les dernières notes de frais ; la liste complète est dans « Mes notes de frais ».
    EXPENSE_REPORTS = 5

    def initialize(human:, user:)
      @human = human
      @user = user
    end

    def kitchen_pending = meals.pending_validation.upcoming.chronological.to_a

    # Accepté, non annulé, DATÉ et à partir d'aujourd'hui. Le scope `upcoming`
    # ne convient pas ici : il garde les lignes sans date.
    def kitchen_upcoming
      meals.where(validation: "accepted").where.not(status: "cancelled").where(date: Date.current..).chronological.to_a
    end

    # Accepté par le membre, pas encore confirmé par le client. `upcoming` : une
    # demande sans date est justement celle dont on attend une réponse.
    def kitchen_unconfirmed
      meals.where(validation: "accepted", status: %w[inquiry requested]).upcoming.chronological.to_a
    end

    def cycle = @cycle ||= Cycle.reference_for

    def cycle_actions
      @cycle_actions ||= human.cycle_actions.for_cycle(cycle).live.active.ordered.to_a
    end

    # Ce que d'autres membres ont confié à celui-ci, dans le même cycle.
    def delegated_actions
      CycleAction.for_cycle(cycle).live.active.where(delegate_to_human_id: human.id).includes(:human).ordered.to_a
    end

    def gathering_actions = human.gathering_actions.active.includes(:gathering).order(created_at: :desc).to_a

    # Les points qu'il porte aux prochains rassemblements, dans l'ordre des dates.
    def carried_agenda_items
      human.carried_agenda_items.pending.joins(:gathering).merge(Gathering.upcoming).includes(:gathering).to_a
    end

    def upcoming_roles
      HumanRole.where(human_id: human.id, date: Date.current..).includes(:role).order(:date, :role_id).limit(ROLES).to_a
    end

    # Ce qui reste à faire, l'échéance la plus proche d'abord ; un statut vide
    # veut dire « à faire ».
    def tasks
      human.tasks.includes(:project).where("tasks.status IS NULL OR tasks.status NOT IN (?)", [Task::STATUS_CLOSED, Task::STATUS_CANCELED])
           .order(Arel.sql("tasks.due_date IS NULL, tasks.due_date, tasks.id")).to_a
    end

    # nil sur le tableau de bord d'un autre membre que soi.
    def expense_reports
      return unless own?

      ExpenseReport.for_human(human.id).includes(:expense_lines).recent_first.limit(EXPENSE_REPORTS).to_a
    end

    def open_expense_reports_count = ExpenseReport.for_human(human.id).where(status: %w[recorded processing]).count

    private

    attr_reader :human, :user

    def own? = user.human_id.present? && human.id == user.human_id

    # Les séjours et leurs clients sont préchargés : chaque ligne dit le dossier.
    def meals = MealOrder.where(responsible_human_id: human.id).includes(stay: :customer)
  end
end
