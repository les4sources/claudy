// L'ARRÊTÉ DU MOIS : le verdict d'abord (si on n'ouvre l'écran que trente
// secondes, c'est cette ligne-là qu'on lit), puis les étapes dans l'ordre du
// travail. Rendu par `Finance::MonthlyCloseController#show`.
import { Head, useForm } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Button, Card, Icon, Notice, PageHeader, Segmented, Status, TextField, type Segment } from '../../../components/ui'
import { keepScroll } from '../../../utils/visits'

type Step = { key: string; title: string; detail: string; status: 'done' | 'todo' | 'warning'; action: { label: string; url: string } | null }

export type Props = {
  guide: GuideProps
  month: string
  months: Segment[]
  steps: Step[]
  blockingCount: number
  closing: { date: string; by: string | null; notes: string | null } | null
  closings: { id: number; label: string; date: string; by: string | null; url: string }[]
  urls: { close: string; reopen: string }
}

export default function Show({ guide, month, months, steps, blockingCount, closing, closings, urls }: Props) {
  return (
    <>
      <Head title={`Arrêté du mois, ${month}`} />
      <PageHeader
        dense
        title={`Arrêté du mois : ${month}`}
        phrase="Tout ce qui doit être fait pour que la comptabilité du mois soit finie."
        actions={
          closing && (
            <ActionButton
              variant="ghost"
              href={urls.reopen}
              confirm={{ title: `Rouvrir ${month} ?`, text: 'Le mois repasse en travail ; tu pourras l’arrêter à nouveau.', confirmLabel: 'Rouvrir le mois' }}
            >
              Rouvrir le mois
            </ActionButton>
          )
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Segmented label="Mois" items={months} />
        <Verdict month={month} closing={closing} blockingCount={blockingCount} closeUrl={urls.close} />
        <Card title="Les étapes" badge={`${steps.filter((step) => step.status === 'done').length} sur ${steps.length}`}>
          <ol className="ui-bk-steps">
            {steps.map((step, index) => (
              <li key={step.key} data-step-status={step.status}>
                {step.status === 'done' ? (
                  <span className="ui-acc-todo-n is-done">
                    <Icon name="check" size={15} />
                  </span>
                ) : (
                  <span className={`ui-acc-todo-n${step.status === 'todo' ? ' is-now' : ''}`}>{index + 1}</span>
                )}
                <div className="ui-acc-todo-t">
                  <b>{step.title}</b>
                  <small>{step.detail}</small>
                  {step.status === 'warning' && <Status kind="pre" label="À vérifier, sans bloquer" />}
                </div>
                {step.action && (
                  <Button small href={step.action.url}>
                    {step.action.label}
                  </Button>
                )}
              </li>
            ))}
          </ol>
        </Card>
        {closings.length > 0 && (
          <Card title="Mois arrêtés">
            <ul className="ui-bk-tasks">
              {closings.map((past) => (
                <li key={past.id}>
                  <a href={past.url}>{past.label}</a>, arrêté le {past.date}
                  {past.by && ` par ${past.by}`}
                </li>
              ))}
            </ul>
          </Card>
        )}
      </div>
    </>
  )
}

// L'état affiché ne contredit jamais l'état réel : un mouvement arrivé après
// l'arrêté rouvre la question, et l'écran le dit au lieu de rester vert.
function Verdict({ month, closing, blockingCount, closeUrl }: { month: string; closing: Props['closing']; blockingCount: number; closeUrl: string }) {
  const points = `${blockingCount} point${blockingCount > 1 ? 's' : ''}`
  if (closing) {
    return (
      <Notice tone={blockingCount > 0 ? 'todo' : 'ok'} title={blockingCount > 0 ? 'Mois arrêté, mais quelque chose a bougé depuis' : 'Mois arrêté'}>
        <p>
          Arrêté le {closing.date}
          {closing.by && ` par ${closing.by}`}.
        </p>
        {closing.notes && <p>« {closing.notes} »</p>}
        {blockingCount > 0 && (
          <p>
            {points} {blockingCount > 1 ? 'sont redevenus ouverts' : 'est redevenu ouvert'} depuis l’arrêté : regarde ci-dessous.
          </p>
        )}
      </Notice>
    )
  }
  if (blockingCount > 0) {
    return (
      <Notice tone="todo" title={`${points} à traiter`}>
        Le mois ne pourra être arrêté qu’ensuite.
      </Notice>
    )
  }
  return <CloseForm month={month} url={closeUrl} />
}

function CloseForm({ month, url }: { month: string; url: string }) {
  const form = useForm({ notes: '' })
  return (
    <Notice tone="ok" title="Tout est fait">
      <p>Il ne reste qu’à arrêter le mois.</p>
      <form
        className="ui-bk-inline"
        onSubmit={(event) => {
          event.preventDefault()
          form.post(url, keepScroll)
        }}
      >
        <TextField label="Note (facultative)" value={form.data.notes} onChange={(event) => form.setData('notes', event.target.value)} />
        <Button type="submit" variant="primary" loading={form.processing}>
          Arrêter {month}
        </Button>
      </form>
    </Notice>
  )
}
