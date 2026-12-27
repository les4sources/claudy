module Settings
  # Le réglage d'un pôle : sa fiche, ses membres, et son budget de l'année.
  class TeamProps < BaseProps
    def form(team)
      shell = form_shell(team, index: view.teams_path)
      {
        team: { name: field(team.name), kind: field(team.kind), analytic_code: field(team.analytic_code),
                parent_id: field(team.parent_id), description_html: rich_html(team.description) },
        kinds: choices(Team::KIND_LABELS),
        # Deux niveaux, pas trois : seul un pôle racine peut en regrouper d'autres.
        parents: records_with(team.parent, Team.roots.where.not(id: team.id).ordered),
        members: (members(team) if team.persisted?),
        editor: editor,
        **shell, urls: shell[:urls].merge(back: team.persisted? ? view.team_path(team) : view.teams_path)
      }
    end

    # `reference` : le réel de l'année d'avant, qui préremplit un budget neuf.
    def budget(team, budget, reference: nil)
      {
        team: team.name,
        year: budget.year,
        budget: { revenue_cents: budget.revenue_cents, expense_cents: budget.expense_cents, notes: field(budget.notes) },
        fresh: budget.new_record?,
        reference: ({ revenue_cents: reference.revenue_cents, expense_cents: reference.expense_cents } if reference&.any?),
        urls: { index: view.organisation_teams_path, team: view.team_path(team, year: budget.year, anchor: "comptes"),
                submit: view.team_budget_path(team, budget.year) }
      }
    end

    private

    def members(team)
      memberships = team.active_memberships.includes(:human).sort_by { |membership| membership.human.name.to_s }
      {
        list: memberships.map do |membership|
          { id: membership.id, person: AvatarProps.for(membership.human), role: membership.role, url: view.team_membership_path(team, membership) }
        end,
        roles: choices(TeamMembership::ROLE_LABELS),
        addable: records(Human.ordered_addable_to(team)),
        url: view.team_memberships_path(team)
      }
    end
  end
end
