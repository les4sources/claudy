// Les actions d'un membre sur un cycle. Un cycle clos se lit encore, sans un
// seul bouton. Rendu par `OrganisationController#member` (`Cycles::MemberProps`).
import { Head } from '@inertiajs/react'

import type { Choices } from '../../components/cycles/ActionFields'
import { ActionGroups, type Group } from '../../components/cycles/ActionGroups'
import { AddAction } from '../../components/cycles/AddAction'
import { CycleNav } from '../../components/cycles/CycleNav'
import { Load, type MemberLoad } from '../../components/cycles/Load'
import { CategoryBadge, HoursSplit, hoursText, plural } from '../../components/cycles/parts'
import { Targets } from '../../components/cycles/Targets'
import type { ActionRow, AvatarPerson, Cycle, ReportHours, Target } from '../../components/cycles/types'
import { ActionButton, Avatar, Button, Card, Check, Empty, Notice, PageHeader, Stat, Stats, Status, type StatusKind } from '../../components/ui'
import { hours } from '../../utils/hours'
import { sendVisit } from '../../utils/visits'

type Settled = ActionRow & { outcome: { kind: StatusKind; label: string }; movedTo: string | null; done: boolean; back: { label: string; url: string } | null }
type GatheringAction = { id: number; label: string; completed: boolean; toggleUrl: string; gathering: string; gatheringUrl: string }
type Request = { person: AvatarPerson; actions: { id: number; label: string; hours: number }[] }

type Base = {
  human: { id: number; name: string }
  gatheringActions: GatheringAction[]
  archivesCount: number
  urls: { home: string; archives: string; newCycle: string; actions: string; reorder: string; archiveCompleted: string; targets: string }
}

type OnCycle = {
  cycle: Cycle
  readonly: boolean
  closedOn: string | null
  previousCycle: { name: string; url: string } | null
  nextCycle: { name: string; url: string } | null
  load: MemberLoad | null
  report: ReportHours | null
  targets: Target[]
  groups: Group[]
  settled: Settled[]
  requests: Request[]
} & Choices

export type Props = Base & ({ cycle: null } | OnCycle)

export default function Member(props: Props) {
  const { human, cycle, gatheringActions, archivesCount, urls } = props
  return (
    <>
      <Head title={`Actions de ${human.name}`} />
      <PageHeader
        crumbs={[{ label: 'Cycles', href: urls.home }, { label: human.name }]}
        title={human.name}
        phrase={cycle ? `Ses actions dans « ${cycle.name} ».` : undefined}
        actions={
          <Button variant="ghost" icon="archive" href={urls.archives}>
            {archivesCount > 0 ? `Archives (${archivesCount})` : 'Archives'}
          </Button>
        }
      />
      {props.cycle ? (
        <OnCycleView {...props} />
      ) : (
        <Empty title="Aucun cycle" action={<Button variant="primary" href={urls.newCycle}>Créer un cycle</Button>}>
          Les actions vivent dans un cycle : crée-en un pour commencer.
        </Empty>
      )}
      {!cycle && gatheringActions.length > 0 && <GatheringActions actions={gatheringActions} />}
    </>
  )
}

function OnCycleView(props: Base & OnCycle) {
  const { human, cycle, readonly, closedOn, previousCycle, nextCycle, load, report, targets, groups, settled, requests, categories, teams, gatheringActions, urls } = props
  const choices = { categories, teams }
  return (
    <>
      <CycleNav cycle={cycle} previous={previousCycle} next={nextCycle} newUrl={urls.newCycle} />
      <div className="ui-split">
        {/* Changer de cycle repart d'une page neuve : rien de tapé n'y passe. */}
        <div className="ui-stack" key={cycle.id}>
          {readonly && (
            <Notice title="Ce cycle est clos">
              Depuis le {closedOn}. Ses actions ne se modifient plus. <a href={cycle.url}>Voir le bilan du collectif</a>
            </Notice>
          )}
          {!readonly && <AddAction url={urls.actions} humanId={human.id} cycleId={cycle.id} choices={choices} />}
          <ActionGroups groups={groups} readonly={readonly} humanId={human.id} cycleId={cycle.id} nextCycle={nextCycle?.name ?? null} choices={choices} urls={urls} />
          {settled.length > 0 && <SettledCard actions={settled} readonly={readonly} />}
        </div>
        <aside className="ui-stack" aria-label="Autour des actions">
          {load && <Load load={load} />}
          {report && (
            <Card title="Bilan du cycle">
              <div className="cy-load">
                <Stats label="Heures du cycle">
                  <Stat label="Prévu" value={hours(report.planned)} />
                  <Stat label="Fait" value={hours(report.done)} />
                </Stats>
                <HoursSplit report={report} />
              </div>
            </Card>
          )}
          <Targets targets={targets} readonly={readonly} humanId={human.id} cycleId={cycle.id} url={urls.targets} />
          {gatheringActions.length > 0 && <GatheringActions actions={gatheringActions} />}
          {requests.length > 0 && <Requests requests={requests} />}
        </aside>
      </div>
    </>
  )
}

// Faites (barrées), passées au suivant, abandonnées ; archivées comprises
// (Michael, 2026-12-09) : on les relit en fin de cycle.
function SettledCard({ actions, readonly }: { actions: Settled[]; readonly: boolean }) {
  const done = actions.filter((action) => action.done).length
  return (
    <Card title="Déjà tranchées dans ce cycle" badge={actions.length} sub={done > 0 ? `Dont ${plural(done, 'faite')}.` : undefined}>
      <ul className="ui-todos">
        {actions.map((action) => (
          <li key={action.id} className={`ui-todo${action.done ? ' is-done' : ''}`}>
            <div className="ui-todo-m">
              <span className="ui-todo-t">{action.label}</span>
              <span className="ui-todo-s">
                <Status kind={action.outcome.kind} label={action.movedTo ? `${action.outcome.label} (${action.movedTo})` : action.outcome.label} />
                <CategoryBadge action={action} />
                {hoursText(action)}
              </span>
            </div>
            {action.back && !readonly && (
              <ActionButton small variant="ghost" icon="undo" method="patch" href={action.back.url}>
                {action.back.label}
              </ActionButton>
            )}
          </li>
        ))}
      </ul>
    </Card>
  )
}

function GatheringActions({ actions }: { actions: GatheringAction[] }) {
  return (
    <Card title="Décidées en rassemblement">
      <ul className="ui-todos cy-targets">
        {actions.map(({ id, label, completed, toggleUrl, gathering, gatheringUrl }) => (
          <li key={id} className={`ui-todo${completed ? ' is-done' : ''}`}>
            <Check checked={completed} label={completed ? `Rouvrir « ${label} »` : `Marquer « ${label} » comme faite`} onToggle={() => sendVisit('patch', toggleUrl)} />
            <div className="ui-todo-m">
              <span className="ui-todo-t">{label}</span>
              <span className="ui-todo-s">
                <a href={gatheringUrl}>{gathering}</a>
              </span>
            </div>
          </li>
        ))}
      </ul>
    </Card>
  )
}

function Requests({ requests }: { requests: Request[] }) {
  return (
    <Card title="Demandé au collectif">
      {requests.map(({ person, actions }) => (
        <div key={person.name} className="cy-request">
          <Avatar person={person} small />
          <div>
            <p className="cy-h">{person.name}</p>
            <ul className="cy-lines">
              {actions.map((action) => (
                <li key={action.id}>
                  {action.label} {action.hours > 0 && <span className="ui-muted">{hours(action.hours)}</span>}
                </li>
              ))}
            </ul>
          </div>
        </div>
      ))}
    </Card>
  )
}
