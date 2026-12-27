module Settings
  # L'équipe (`humans/*`). Les pôles se LISENT ici et se modifient dans l'écran du
  # pôle : deux écrans d'édition feraient deux vérités pour la même donnée.
  class HumanProps < BaseProps
    def index
      {
        humans: Human.including_inactive.includes(team_memberships: :team).map do |human|
          { id: human.id, name: human.name, person: AvatarProps.for(human), url: view.human_path(human),
            active: !human.inactive?, summary: human.summary.presence, teams: teams(human),
            cycle: { active: human.cycle_active?, url: view.toggle_cycle_active_human_path(human) } }
        end,
        new_url: view.new_human_path
      }
    end

    def show(human)
      teams = teams(human)
      {
        human: {
          name: human.name, active: !human.inactive?, photo_url: (human.photo_url(:profile) if human.photo?),
          email: human.email.presence, phone: human.phone.presence, summary: human.summary.presence,
          iban: human.iban_masked, description_html: human.description.to_s.presence,
          account_email: human.user&.email
        },
        teams: teams,
        urls: {
          index: view.humans_path, edit: view.edit_human_path(human), destroy: view.human_path(human),
          create_account: view.create_account_human_path(human),
          resend_invitation: view.resend_invitation_human_path(human),
          access: view.access_roles_path,
          # Un seul pôle : on y va tout droit. Sinon il faut d'abord choisir.
          edit_teams: teams.one? ? teams.first[:edit_url] : view.teams_path
        }
      }
    end

    def form(human)
      shell = form_shell(human, index: view.humans_path)
      {
        human: {
          name: field(human.name), email: field(human.email), phone: field(human.phone), summary: field(human.summary),
          iban: field(human.iban), iban_holder_name: field(human.iban_holder_name),
          carrier_payee_id: field(human.carrier_payee_id), photo_url: photo(human),
          description_html: rich_html(human.description), active: !human.inactive?,
          roles_enabled: human.roles_enabled, actions_enabled: human.actions_enabled,
          # `nil` sans compte d'accès : il n'y a rien à restreindre.
          restricted: human.user&.restricted_to_experiences?
        },
        third_parties: records_with(human.carrier_payee, ThirdParty.actives.suppliers.ordered),
        editor: editor,
        **shell, urls: shell[:urls].merge(back: human.persisted? ? view.human_path(human) : view.humans_path)
      }
    end

    private

    def teams(human)
      human.team_memberships.select(&:team).sort_by { |membership| membership.team.name }.map do |membership|
        team = membership.team
        { id: team.id, name: team.name, url: view.team_path(team), edit_url: view.edit_team_path(team),
          kind: (team.kind_label if team.kind), role: membership.role_label, referent: membership.role == "referent" }
      end
    end
  end
end
