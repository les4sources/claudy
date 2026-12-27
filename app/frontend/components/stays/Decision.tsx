// Répondre à une demande : le rappel du séjour d'un côté, la réponse de l'autre.
import { Head } from '@inertiajs/react'
import type { FormEvent, ReactNode } from 'react'

import { Button, Card, Facts, FormActions, Money, PageHeader, Status } from '../ui'
import type { StatusOf } from './types'

export type DecisionStay = { id: number; name: string; email: string | null; dates: string; status: StatusOf; totalCents: number; dueCents: number }
export type DecisionUrls = { index: string; stay: string; submit: string }

export function Decision({
  title,
  phrase,
  stay,
  urls,
  submitLabel,
  danger = false,
  sending,
  onSubmit,
  children,
}: {
  title: string
  phrase: string
  stay: DecisionStay
  urls: DecisionUrls
  submitLabel: string
  danger?: boolean
  sending: boolean
  onSubmit: () => void
  children: ReactNode
}) {
  const submit = (event: FormEvent) => {
    event.preventDefault()
    onSubmit()
  }
  return (
    <>
      <Head title={title} />
      <PageHeader crumbs={[{ label: 'Séjours', href: urls.index }, { label: `Séjour ${stay.id}`, href: urls.stay }, { label: title }]} title={title} phrase={phrase} />
      <div className="ui-sy-decide">
        <Card title="Le séjour">
          <Facts
            items={[
              { label: 'Client', value: stay.name },
              { label: 'Email', value: stay.email },
              { label: 'Dates', value: stay.dates },
              { label: 'Statut', value: <Status {...stay.status} /> },
              { label: 'Total', value: <Money cents={stay.totalCents} strong /> },
              { label: 'Reste dû', value: <Money cents={stay.dueCents} /> },
            ]}
          />
        </Card>
        <Card title="Ta réponse">
          <form className="ui-stack" onSubmit={submit} noValidate>
            {children}
            <FormActions>
              <Button type="submit" variant={danger ? 'danger' : 'primary'} loading={sending}>
                {submitLabel}
              </Button>
              <Button variant="ghost" href={urls.stay}>
                Annuler
              </Button>
            </FormActions>
          </form>
        </Card>
      </div>
    </>
  )
}
