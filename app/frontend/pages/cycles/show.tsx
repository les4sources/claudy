// Le bilan d'un cycle : ce que chacun a fait, reporté, abandonné.
// Rendu par `CyclesController#show` (`Cycles::PageProps`).
import { Head } from '@inertiajs/react'

import { CategoryBadge, CycleTags, Deferred, HoursSplit, TargetsRead, hoursText, plural } from '../../components/cycles/parts'
import type { ActionRow, AvatarPerson, Cycle, ReportHours, Target } from '../../components/cycles/types'
import { Avatar, Button, Card, Empty, Icon, PageHeader, Stat, Stats } from '../../components/ui'
import { hours } from '../../utils/hours'

type Member = {
  id: number
  person: AvatarPerson
  url: string
  actionsCount: number
  hours: ReportHours
  donePercent: number
  targets: Target[]
  done: ActionRow[]
  deferred: ActionRow[]
  dropped: ActionRow[]
  pending: ActionRow[]
}

export type Props = {
  cycle: Cycle
  closedOn: string | null
  previousCycle: Cycle | null
  nextCycle: Cycle | null
  totals: ReportHours
  members: Member[]
  urls: { home: string; index: string; edit: string; new: string }
}

export default function Show({ cycle, closedOn, previousCycle, nextCycle, totals, members, urls }: Props) {
  const percent = totals.planned > 0 ? Math.round((totals.done / totals.planned) * 100) : 0
  const empty = members.every((member) => member.actionsCount === 0)
  return (
    <>
      <Head title={cycle.name} />
      <PageHeader
        crumbs={[{ label: 'Cycles', href: urls.home }, { label: 'Tous les cycles', href: urls.index }, { label: cycle.name }]}
        tags={<CycleTags cycle={cycle} />}
        title={cycle.name}
        phrase={`${cycle.dates} (${cycle.duration})${closedOn ? `, clos le ${closedOn}` : ''}.`}
        actions={
          <>
            {cycle.closingUrl && (
              <Button variant="primary" href={cycle.closingUrl}>
                Clôturer ce cycle
              </Button>
            )}
            <Button icon="pencil" href={urls.edit}>
              Modifier
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <div className="cy-around">
          {previousCycle && (
            <Button small variant="ghost" icon="left" href={previousCycle.url}>
              {previousCycle.name}
            </Button>
          )}
          <Button small variant="ghost" icon={nextCycle ? 'right' : 'plus'} href={nextCycle?.url ?? urls.new}>
            {nextCycle?.name ?? 'Créer le cycle suivant'}
          </Button>
        </div>
        <Card title="Le collectif">
          <div className="cy-load">
            <Stats label="Heures du collectif">
              <Stat label="Prévu" value={hours(totals.planned)} />
              <Stat label="Fait" value={hours(totals.done)} sub={totals.planned > 0 ? `${percent} % du prévu` : undefined} />
              <Stat label="Passé au suivant" value={hours(totals.deferred)} />
              <Stat label="Abandonné" value={hours(totals.dropped)} />
            </Stats>
            <HoursSplit report={totals} />
          </div>
        </Card>
        {empty ? (
          <Empty title="Aucune action dans ce cycle">Chacun ajoute les siennes depuis sa page.</Empty>
        ) : (
          <div className="ui-card cy-members">
            {members.map((member) => (
              <MemberReport key={member.id} member={member} />
            ))}
          </div>
        )}
      </div>
    </>
  )
}

function MemberReport({ member }: { member: Member }) {
  const { person, url, actionsCount, hours: report, donePercent, targets, done, deferred, dropped, pending } = member
  return (
    <details className="cy-member">
      <summary>
        <Avatar person={person} />
        <span className="cy-member-n">
          <strong>{person.name}</strong>
          <small>{actionsCount === 0 ? 'Rien de prévu' : plural(actionsCount, 'action')}</small>
        </span>
        <span className="cy-member-b">{report.planned > 0 && <HoursSplit report={report} legend={false} />}</span>
        <span className="cy-member-h">
          {report.planned > 0 && (
            <>
              <strong>{hours(report.done)}</strong> sur {hours(report.planned)}
              <small>{donePercent} % fait</small>
            </>
          )}
        </span>
        <span className="cy-member-c">
          <Icon name="right" size={16} />
        </span>
      </summary>
      <div className="cy-member-d">
        <TargetsRead targets={targets} />
        {actionsCount > 0 && (
          <div className="cy-cols">
            <Column title="Fait" actions={done} />
            <Column title="Passé au suivant" actions={deferred} />
            <Column title="Abandonné" actions={dropped} />
            {pending.length > 0 && <Column title="Encore en jeu" actions={pending} />}
          </div>
        )}
        <Button small href={url}>
          Ouvrir sa page
        </Button>
      </div>
    </details>
  )
}

function Column({ title, actions }: { title: string; actions: ActionRow[] }) {
  return (
    <div>
      <p className="cy-h">
        {title} <span className="ui-muted">{actions.length}</span>
      </p>
      {actions.length === 0 ? (
        <p className="ui-muted ui-small">Rien</p>
      ) : (
        <ul className="cy-lines">
          {actions.map((action) => (
            <li key={action.id}>
              {action.label}
              <span className="ui-todo-s">
                <CategoryBadge action={action} />
                {hoursText(action)}
                <Deferred count={action.deferralCount} />
              </span>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
