// Refuser une activité réservée : la raison part au client.
// Rendu par `ExperienceBookingsController#new_refusal`.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, Facts, FormActions, PageHeader, TextArea, UnsavedGuard } from '../../components/ui'

export type Props = {
  booking: { name: string; date: string; time: string; participants: number; client: string }
  urls: { submit: string; board: string }
}

export default function NewRefusal({ booking, urls }: Props) {
  const form = useForm({ refusalReason: '' })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!form.data.refusalReason.trim()) return form.setError('refusalReason', 'Écris une raison : c’est elle que le client reçoit.')
    form.transform((data) => ({ experience_booking: { refusal_reason: data.refusalReason } }))
    form.patch(urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title="Refuser une activité" />
      <PageHeader
        crumbs={[{ label: 'Activités réservées', href: urls.board }, { label: 'Refuser' }]}
        title="Refuser une activité"
        phrase="Le client reçoit ta raison et peut choisir un autre créneau."
      />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <Facts
          items={[
            { label: 'Activité', value: booking.name },
            { label: 'Quand', value: `${booking.date} à ${booking.time}` },
            { label: 'Pour', value: `${booking.client}, ${booking.participants} participant${booking.participants > 1 ? 's' : ''}` },
          ]}
        />
        <TextArea
          label="Raison du refus"
          rows={4}
          autoFocus
          value={form.data.refusalReason}
          error={form.errors.refusalReason}
          hint="Le client la lit telle quelle."
          onChange={(event) => {
            form.setData('refusalReason', event.target.value)
            form.clearErrors('refusalReason')
          }}
        />
        <FormActions>
          <Button type="submit" variant="danger" loading={form.processing}>
            Refuser et prévenir le client
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.board}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
