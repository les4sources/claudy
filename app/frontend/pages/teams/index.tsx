// Les pôles à régler. Rendu par `TeamsController#index` (`Teams::DirectoryProps`).
import { RecordList } from '../../components/settings/RecordList'
import { AvatarStack, Badge, type AvatarPerson } from '../../components/ui'

export type TeamEntry = {
  id: number
  name: string
  url: string
  kind: string | null
  parent: string | null
  analyticCode: string | null
  referents: string[]
  people: AvatarPerson[]
}

export default function Index({ teams, newUrl }: { teams: (TeamEntry & { editUrl: string })[]; newUrl: string }) {
  return (
    <RecordList
      title="Pôles"
      phrase="Des pôles analytiques fins, sous des pôles économiques et des services support."
      newLabel="Nouveau pôle"
      newUrl={newUrl}
      rows={teams}
      empty="Aucun pôle pour l’instant."
      columns={[
        {
          key: 'name',
          label: 'Pôle',
          render: ({ name, parent, editUrl }) => (
            <span className={`ui-set-who${parent ? ' ui-team-child' : ''}`}>
              <a href={editUrl}>{name}</a>
              {parent && <small>sous {parent}</small>}
            </span>
          ),
        },
        { key: 'kind', label: 'Type', mobile: 'bare', render: ({ kind }) => (kind ? <Badge tone="teal">{kind}</Badge> : <span className="ui-muted">Non classé</span>) },
        { key: 'code', label: 'Code analytique', render: ({ analyticCode }) => analyticCode ?? <span className="ui-muted">—</span> },
        { key: 'referents', label: 'Référent·e·s', render: ({ referents }) => (referents.length > 0 ? referents.join(', ') : <span className="ui-muted">—</span>) },
        { key: 'people', label: 'Membres', render: ({ people }) => (people.length > 0 ? <AvatarStack people={people} small /> : <span className="ui-muted">Personne</span>) },
        { key: 'page', label: 'Page du pôle', actions: true, align: 'right', render: ({ name, url }) => <a href={url} aria-label={`Voir la page de ${name}`}>Voir sa page</a> },
      ]}
    />
  )
}
