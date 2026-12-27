// L'équipe. Rendu par `HumansController#index` (`Settings::HumanProps`).
import { RecordList } from '../../components/settings/RecordList'
import { Avatar, Badge, Check, Status, type AvatarPerson } from '../../components/ui'
import { sendVisit } from '../../utils/visits'

export type TeamOf = { id: number; name: string; url: string; editUrl: string; kind: string | null; role: string; referent: boolean }

export type Props = {
  humans: { id: number; name: string; person: AvatarPerson; url: string; active: boolean; summary: string | null; teams: TeamOf[]; cycle: { active: boolean; url: string } }[]
  newUrl: string
}

export default function Index({ humans, newUrl }: Props) {
  return (
    <RecordList
      title="Équipe"
      phrase="Les membres du collectif, leurs pôles et leur accès."
      newLabel="Nouveau membre"
      newUrl={newUrl}
      rows={humans}
      empty="Pas encore de membre."
      columns={[
        {
          key: 'name',
          label: 'Nom',
          render: ({ person, name, url }) => (
            <span className="ui-set-name">
              <Avatar person={person} />
              <a href={url}>{name}</a>
            </span>
          ),
        },
        { key: 'status', label: 'Statut', mobile: 'bare', render: ({ active }) => <Status kind={active ? 'ok' : 'off'} label={active ? 'Actif' : 'Inactif'} /> },
        { key: 'summary', label: 'Résumé', mobile: 'bare', render: ({ summary }) => summary },
        {
          key: 'teams',
          label: 'Pôles',
          render: ({ teams }) =>
            teams.length === 0 ? (
              <span className="ui-muted">—</span>
            ) : (
              <span className="ui-badges">
                {teams.map((team) => (
                  <a key={team.id} href={team.url} title={team.role}>
                    <Badge tone={team.referent ? 'teal' : 'neutral'}>{team.referent ? `★ ${team.name}` : team.name}</Badge>
                  </a>
                ))}
              </span>
            ),
        },
        {
          key: 'cycle',
          label: 'Cycles',
          render: ({ name, cycle }) => <Check checked={cycle.active} label={`${name} participe aux cycles`} onToggle={() => sendVisit('patch', cycle.url)} />,
        },
      ]}
    />
  )
}
