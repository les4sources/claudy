module Teams
  # Tous les pôles : l'annuaire en cartes (Organisation › Pôles) et la liste des
  # réglages (Paramètres › Pôles).
  class DirectoryProps
    def initialize(view:)
      @view = view
    end

    # Chaque carte porte les comptes de l'année (Michael, 2026-10-18) : résultat,
    # budget consommé, factures à valider. Le détail est sur la page du pôle.
    def cards(year: Date.current.year)
      snapshots = Accounts.snapshots(teams, year: year)
      { year: year, teams: teams.map { |team| entry(team).merge(snapshot: snapshot(snapshots.fetch(team.id))) } }
    end

    def settings
      { teams: teams.map { |team| entry(team).merge(edit_url: view.edit_team_path(team)) }, new_url: view.new_team_path }
    end

    private

    attr_reader :view

    # Les pôles racines d'abord, chacun suivi de ses enfants : la hiérarchie à
    # deux niveaux se lit dans l'ordre de la liste. Un pôle dont le parent a
    # disparu se range à la fin plutôt que de disparaître avec lui.
    def teams
      @teams ||= begin
        all = Team.includes(:parent, active_memberships: :human).ordered.to_a
        ranked = all.select { |team| team.parent_id.nil? }.flat_map { |root| [root] + all.select { |team| team.parent_id == root.id } }
        ranked + (all - ranked)
      end
    end

    def entry(team)
      people = team.active_memberships.sort_by { |membership| [membership.role == "referent" ? 0 : 1, membership.human.name.to_s] }
      {
        id: team.id, name: team.name, url: view.team_path(team), kind: team.kind_label, parent: team.parent&.name,
        analytic_code: team.analytic_code.presence,
        referents: people.select { |membership| membership.role == "referent" }.map { |membership| membership.human.name },
        people: people.map { |membership| AvatarProps.for(membership.human) }
      }
    end

    def snapshot(snapshot)
      { net_cents: snapshot.net_cents, budget_percent: snapshot.budget_percent, to_validate_count: snapshot.to_validate_count }
    end
  end
end
