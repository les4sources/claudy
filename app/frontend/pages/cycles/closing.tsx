// Clôturer un cycle : on tranche ce qui reste, membre par membre, puis on ferme.
// Rendu par `CyclesController#closing` (`Cycles::PageProps`).
import { Head, router } from '@inertiajs/react'
import { useState, type CSSProperties } from 'react'

import { CategoryBadge, Deferred, TargetsRead, hoursText, plural } from '../../components/cycles/parts'
import type { ActionRow, AvatarPerson, Cycle, Target } from '../../components/cycles/types'
import { ActionButton, Button, Card, Empty, Notice, PageHeader } from '../../components/ui'
import { keep } from '../../utils/visits'

type Pending = ActionRow & { defaultOutcome: string; settleUrl: string }
type Member = { id: number; person: AvatarPerson; doneCount: number; settledCount: number; targets: Target[]; pending: Pending[] }

export type Props = {
  cycle: Cycle
  nextCycle: Cycle | null
  ritualsCount: number
  waitingCount: number
  pendingCount: number
  members: Member[]
  urls: { home: string; new: string; close: string }
}

export default function Closing({ cycle, nextCycle, ritualsCount, waitingCount, pendingCount, members, urls }: Props) {
  return (
    <>
      <Head title={`Clôturer « ${cycle.name} »`} />
      <PageHeader
        crumbs={[{ label: 'Cycles', href: urls.home }, { label: cycle.name, href: cycle.url }, { label: 'Clôturer' }]}
        title={`Clôturer « ${cycle.name} »`}
        phrase="Le moment de finalisation : ce qui est coché est fait, ce qui reste se tranche ensemble."
      />
      <div className="ui-stack">
        {!nextCycle && (
          <Notice
            tone="todo"
            title="Aucun cycle suivant"
            action={
              <Button small variant="primary" href={urls.new}>
                Créer le cycle suivant
              </Button>
            }
          >
            La clôture a besoin d’un cycle où envoyer les rituelles et les reportées.
          </Notice>
        )}
        <Notice title={nextCycle ? `À la clôture, la suite part dans « ${nextCycle.name} »` : 'Ce que fera la clôture'}>
          <ul className="cy-rules">
            <li>{ritualsCount > 1 ? `${ritualsCount} rituelles sont recréées` : `${ritualsCount} rituelle est recréée`} dans le cycle suivant.</li>
            <li>{waitingCount > 1 ? `${waitingCount} reportées passent` : `${waitingCount} reportée passe`} au cycle suivant.</li>
            <li>Ce qui n’est ni coché ni trié est archivé comme abandonné.</li>
          </ul>
        </Notice>
        {members.length === 0 && <Empty title="Aucune action dans ce cycle">Tu peux le fermer tel quel.</Empty>}
        {members.map((member) => (
          <MemberCard key={member.id} member={member} canDefer={nextCycle !== null} />
        ))}
        <section className="ui-card cy-close" aria-label="Fermer le cycle">
          <div>
            <p>
              <strong>{pendingCount > 0 ? `${plural(pendingCount, 'action')} encore à trancher.` : 'Tout est tranché. Le cycle peut se fermer.'}</strong>
            </p>
            {pendingCount > 0 && <p className="ui-muted ui-small">Tu peux clôturer quand même : ce qui reste suit les règles ci-dessus.</p>}
          </div>
          {nextCycle && (
            <ActionButton
              variant="primary"
              href={urls.close}
              confirm={{ title: `Clôturer « ${cycle.name} » ?`, text: 'Le cycle devient un bilan figé : ses actions ne se modifient plus.', confirmLabel: 'Clôturer le cycle' }}
            >
              Clôturer le cycle
            </ActionButton>
          )}
        </section>
      </div>
    </>
  )
}

function MemberCard({ member, canDefer }: { member: Member; canDefer: boolean }) {
  const { person, doneCount, settledCount, targets, pending } = member
  const counts = [plural(doneCount, 'faite'), settledCount > 0 && plural(settledCount, 'autre tranchée', 'autres tranchées')].filter(Boolean).join(', ')
  return (
    <Card title={person.name} sub={counts} waiting={pending.length}>
      <TargetsRead targets={targets} />
      {pending.length === 0 ? (
        <Empty>Rien à trancher.</Empty>
      ) : (
        <ul className="ui-todos">
          {pending.map((action) => (
            <PendingRow key={action.id} action={action} canDefer={canDefer} />
          ))}
        </ul>
      )}
    </Card>
  )
}

// « Fait » se fête : la ligne s'illumine, le libellé se barre, des étincelles
// s'envolent, puis l'action quitte la liste.
const CELEBRATION = 700

function PendingRow({ action, canDefer }: { action: Pending; canDefer: boolean }) {
  const [celebrating, setCelebrating] = useState(false)
  const done = () => {
    if (celebrating) return
    setCelebrating(true)
    const calm = window.matchMedia?.('(prefers-reduced-motion: reduce)').matches
    window.setTimeout(() => router.patch(action.settleUrl, { as: 'done' }, { ...keep, onFinish: () => setCelebrating(false) }), calm ? 0 : CELEBRATION)
  }
  return (
    <li className={`ui-todo cy-settle${celebrating ? ' is-celebrating' : ''}`}>
      <div className="ui-todo-m">
        <span className="ui-todo-t">{action.label}</span>
        <span className="ui-todo-s">
          <CategoryBadge action={action} />
          {hoursText(action)}
          <Deferred count={action.deferralCount} />
          <span className="ui-muted">Sinon : {action.defaultOutcome}</span>
        </span>
      </div>
      <div className="cy-act">
        <Button small icon="check" onClick={done}>
          Fait
          {celebrating && <Burst />}
        </Button>
        {canDefer && (
          <ActionButton small icon="next" method="patch" href={action.settleUrl} data={{ as: 'next' }}>
            Suivant
          </ActionButton>
        )}
        <ActionButton small variant="ghost" icon="archive" method="patch" href={action.settleUrl} data={{ as: 'drop' }}>
          Archiver
        </ActionButton>
      </div>
    </li>
  )
}

const SPARKS = Array.from({ length: 12 }, (_, index) => {
  const angle = (index / 12) * Math.PI * 2
  const distance = 26 + (index % 4) * 6
  return { '--x': `${Math.round(Math.cos(angle) * distance)}px`, '--y': `${Math.round(Math.sin(angle) * distance) - 6}px` } as CSSProperties
})

function Burst() {
  return (
    <span className="cy-burst" aria-hidden="true">
      {SPARKS.map((spark, index) => (
        <i key={index} style={spark} />
      ))}
    </span>
  )
}
