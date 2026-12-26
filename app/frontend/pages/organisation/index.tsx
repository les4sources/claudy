// L'accueil des Cycles : la charge de chacun, le prochain rassemblement, les
// dernières décisions. Rendu par `OrganisationController#index` (`Cycles::HomeProps`).
import { Head, router } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { LOAD, Mark, plural } from '../../components/cycles/parts'
import type { AvatarPerson, Cycle, LoadState } from '../../components/cycles/types'
import { Avatar, Button, Card, Empty, PageHeader, ProgressBar, Row, Rows, Status, TextField } from '../../components/ui'
import { hours, roughHours } from '../../utils/hours'

type Member = { id: number; person: AvatarPerson; url: string; engaged: number; available: number; percent: number; state: LoadState; pace: number; paceOver: boolean }
type GatheringRef = { name: string; when: string; url: string }
type NextGathering = GatheringRef & {
  location: string | null
  daysUntil: number
  // Rien quand ce type de rassemblement n'a pas d'ordre du jour.
  agenda: { points: { id: number; title: string; done: boolean }[]; totalCount: number; doneCount: number; createUrl: string } | null
}

export type Props = {
  cycle: (Cycle & { daysLeft: number }) | null
  team: { engaged: number; available: number; memberCount: number; overloadedCount: number; idleCount: number }
  members: Member[]
  nextGathering: NextGathering | null
  previousGathering: GatheringRef | null
  decisions: { id: number; title: string; summary: string | null; on: string; url: string }[]
  upcomingCycles: (Cycle & { daysUntil: number })[]
  urls: { cycles: string; newCycle: string; humans: string; agenda: string; decisions: string; newDecision: string }
}

export default function Index({ cycle, team, members, nextGathering, previousGathering, decisions, upcomingCycles, urls }: Props) {
  return (
    <>
      <Head title="Cycles" />
      <PageHeader
        title="Cycles"
        phrase={cycle ? phraseFor(cycle) : 'Aucun cycle pour l’instant.'}
        actions={
          <>
            {cycle?.status.kind === 'todo' && cycle.closingUrl && (
              <Button variant="primary" href={cycle.closingUrl}>
                Clôturer
              </Button>
            )}
            {cycle ? <Button href={cycle.url}>Bilan du cycle</Button> : <Button variant="primary" icon="plus" href={urls.newCycle}>Créer un cycle</Button>}
            <Button variant="ghost" href={urls.cycles}>
              Tous les cycles
            </Button>
          </>
        }
      />
      <div className="ui-split">
        <div className="ui-stack">
          <Card title="La charge du collectif" badge={plural(team.memberCount, 'personne')} sub={cycle ? `${cycle.dates}.` : undefined}>
            {members.length === 0 ? (
              <Empty action={<Button href={urls.humans}>Ouvrir l’équipe</Button>} title="Personne dans les cycles">
                Active des membres dans Paramètres, Équipe.
              </Empty>
            ) : (
              <>
                <TeamLoad team={team} />
                <Rows>
                  {members.map((member) => (
                    <MemberRow key={member.id} member={member} />
                  ))}
                </Rows>
              </>
            )}
          </Card>
        </div>
        <aside className="ui-stack" aria-label="Autour du cycle">
          <GatheringCard next={nextGathering} previous={previousGathering} agendaUrl={urls.agenda} />
          <Card title="Dernières décisions">
            {decisions.length === 0 ? (
              <Empty>Aucune décision consignée.</Empty>
            ) : (
              <Rows>
                {decisions.map((decision) => (
                  <Row key={decision.id} title={decision.title} href={decision.url} sub={[decision.summary && <span className="cy-clamp">{decision.summary}</span>, decision.on]} />
                ))}
              </Rows>
            )}
            <div className="cy-foot">
              <Button small icon="plus" href={urls.newDecision}>
                Consigner
              </Button>
              <Button small variant="ghost" href={urls.decisions}>
                Tout voir
              </Button>
            </div>
          </Card>
          {upcomingCycles.length > 0 && (
            <Card title="Prochains cycles">
              <Rows>
                {upcomingCycles.map((upcoming) => (
                  <Row key={upcoming.id} title={upcoming.name} href={upcoming.url} sub={[upcoming.dates, `Dans ${plural(upcoming.daysUntil, 'jour')}`]} />
                ))}
              </Rows>
            </Card>
          )}
        </aside>
      </div>
    </>
  )
}

function phraseFor({ name, status, daysLeft }: Cycle & { daysLeft: number }) {
  if (status.kind === 'wait') return `Le prochain cycle : ${name}.`
  if (daysLeft < 0) return `${name} : terminé depuis ${plural(-daysLeft, 'jour')}.`
  return daysLeft === 0 ? `${name} : dernier jour.` : `${name} : encore ${plural(daysLeft, 'jour')}.`
}

function TeamLoad({ team }: { team: Props['team'] }) {
  const { engaged, available, overloadedCount, idleCount } = team
  const ratio = available > 0 ? engaged / available : 0
  return (
    <div className="cy-team">
      <ProgressBar
        label="Heures engagées par le collectif"
        value={engaged}
        max={available}
        tone={ratio > 1 ? 'red' : ratio > 0.85 ? 'yellow' : 'green'}
        text={`${hours(Math.round(engaged))} engagées sur ${hours(Math.round(available))}, à raison de 16h par semaine et par personne`}
      />
      <p className="cy-team-s">
        {overloadedCount > 0 && <Status kind="no" label={`${overloadedCount} en surcharge`} />}
        {idleCount > 0 && <Status kind="wait" label={`${idleCount} avec de la place`} />}
      </p>
    </div>
  )
}

function MemberRow({ member }: { member: Member }) {
  const { person, url, engaged, available, percent, state, pace, paceOver } = member
  return (
    <a className="ui-row cy-load-row" href={url}>
      <Avatar person={person} />
      <span className="ui-row-t">{person.name}</span>
      <ProgressBar label={`Charge de ${person.name}`} value={engaged} max={available} tone={LOAD[state].tone} text={available > 0 ? `${LOAD[state].label}, ${percent} %` : undefined} />
      <span className="cy-load-n">
        <strong>{hours(engaged)}</strong>
        {pace > 0 && <small className={paceOver ? 'is-over' : undefined}>{roughHours(pace)} par semaine</small>}
      </span>
    </a>
  )
}

function GatheringCard({ next, previous, agendaUrl }: { next: NextGathering | null; previous: GatheringRef | null; agendaUrl: string }) {
  const when = next && (next.daysUntil === 0 ? 'Aujourd’hui' : next.daysUntil === 1 ? 'Demain' : `Dans ${next.daysUntil} jours`)
  return (
    <Card title="Prochain rassemblement">
      {next ? (
        <>
          <Rows>
            <Row icon="users" title={next.name} href={next.url} sub={[next.when, next.location]} status={<Status kind="pre" label={when ?? ''} />} />
          </Rows>
          {next.agenda && <Agenda agenda={next.agenda} url={next.url} />}
        </>
      ) : (
        <Empty>
          Aucun moment à venir. <a href={agendaUrl}>Ouvrir l’agenda</a>
        </Empty>
      )}
      {previous && (
        <div className="cy-foot">
          <Button small variant="ghost" icon="left" href={previous.url} title={`${previous.name}, ${previous.when}`}>
            Rassemblement précédent
          </Button>
        </div>
      )}
    </Card>
  )
}

function Agenda({ agenda, url }: { agenda: NonNullable<NextGathering['agenda']>; url: string }) {
  const { points, totalCount, doneCount, createUrl } = agenda
  const [title, setTitle] = useState('')
  const [busy, setBusy] = useState(false)
  const more = totalCount - points.length
  // Le point rejoint l'ordre du jour, et la page du rassemblement s'ouvre.
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!title.trim()) return
    setBusy(true)
    router.post(createUrl, { agenda_item: { title: title.trim(), list: 'atelier' } }, { onFinish: () => setBusy(false) })
  }
  return (
    <div className="cy-agenda">
      <p className="cy-h">
        Ordre du jour {totalCount > 0 && <span className="ui-muted">{doneCount > 0 ? `${doneCount} sur ${totalCount} traités` : plural(totalCount, 'point')}</span>}
      </p>
      {points.length === 0 ? (
        <p className="ui-muted ui-small">Encore vide : ajoute le premier point.</p>
      ) : (
        <ul className="cy-points">
          {points.map((point) => (
            <li key={point.id}>
              <Mark checked={point.done} label={point.done ? 'Traité' : 'À traiter'} />
              {point.title}
            </li>
          ))}
        </ul>
      )}
      {more > 0 && <a href={url}>Et {plural(more, 'autre')}</a>}
      <form className="cy-inline" onSubmit={submit}>
        <TextField label="Nouveau point" hideLabel placeholder="Ajouter un point…" autoComplete="off" value={title} onChange={(event) => setTitle(event.target.value)} />
        <Button type="submit" small loading={busy}>
          Ajouter
        </Button>
      </form>
    </div>
  )
}
