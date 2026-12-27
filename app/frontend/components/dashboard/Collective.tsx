import { sendVisit } from '../../utils/visits'
import { Card, Check, Empty, Row, Rows } from '../ui'

type GatheringLink = { gathering: string; gatheringUrl: string }
export type CollectiveWork = {
  cycle: {
    name: string
    hours: string | null
    actions: { id: number; title: string; detail: string }[]
    delegated: { id: number; title: string; detail: string }[]
  } | null
  memberUrl: string
  gatheringActions: ({ id: number; title: string; toggleUrl: string } & GatheringLink)[]
  points: ({ id: number; title: string } & GatheringLink)[]
  roles: { id: number; date: string; name: string; phone: boolean }[]
}

export function CycleCard({ work }: { work: CollectiveWork }) {
  const { cycle } = work
  return (
    <Card title="Mes actions du cycle" sub={cycle ? [cycle.name, cycle.hours && `${cycle.hours} prévues`].filter(Boolean).join(' · ') : undefined}>
      {!cycle && <Empty>Aucun cycle en cours.</Empty>}
      {cycle && cycle.actions.length + cycle.delegated.length === 0 && <Empty>Aucune action en cours dans ce cycle.</Empty>}
      {cycle && (
        <Rows>
          {[...cycle.actions, ...cycle.delegated].map((action) => (
            <Row key={action.id} icon="cycle" title={action.title} sub={[action.detail]} />
          ))}
        </Rows>
      )}
      <a className="ui-card-link ui-card-foot" href={work.memberUrl}>
        Ouvrir mon cycle
      </a>
    </Card>
  )
}

// Cocher d'ici, c'est fait : l'action quitte la liste.
export function GatheringCard({ work }: { work: CollectiveWork }) {
  const { gatheringActions, points } = work
  return (
    <Card title="Mes actions de rassemblement">
      {gatheringActions.length + points.length === 0 && <Empty>Rien à faire pour un rassemblement.</Empty>}
      <Rows>
        {gatheringActions.map((action) => (
          <Row
            key={action.id}
            lead={<Check checked={false} label={`Fait : ${action.title}`} onToggle={() => sendVisit('patch', action.toggleUrl)} />}
            title={action.title}
            sub={[<a href={action.gatheringUrl}>{action.gathering}</a>]}
          />
        ))}
        {points.map((point) => (
          <Row key={`point-${point.id}`} icon="users" title={point.title} href={point.gatheringUrl} sub={[`Point que tu portes, ${point.gathering}`]} />
        ))}
      </Rows>
    </Card>
  )
}

export function RolesCard({ work }: { work: CollectiveWork }) {
  return (
    <Card title="Mes prochains rôles du jour">
      {work.roles.length === 0 ? (
        <Empty>Aucun rôle prévu.</Empty>
      ) : (
        <Rows>
          {work.roles.map((role) => (
            <Row key={role.id} icon="moon" title={role.date} sub={[role.phone ? `${role.name}, ligne de garde` : role.name]} />
          ))}
        </Rows>
      )}
    </Card>
  )
}
