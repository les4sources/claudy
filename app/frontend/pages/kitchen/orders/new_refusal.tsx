// « Pas possible » : la cuisine refuse une demande, ou se désiste, et dit
// pourquoi. Rendu par `Kitchen::OrdersController#new_refusal`.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, Facts, FormActions, PageHeader, TextArea, UnsavedGuard } from '../../../components/ui'

export type Props = {
  order: { label: string; client: string; people: string; date: string }
  urls: { submit: string; board: string }
}

export default function NewRefusal({ order, urls }: Props) {
  const form = useForm({ refusalReason: '' })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!form.data.refusalReason.trim()) return form.setError('refusalReason', 'Dis en un mot pourquoi, l’accueil en a besoin pour rappeler le client.')
    form.transform((data) => ({ meal_order: { refusal_reason: data.refusalReason } }))
    form.patch(urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title="Pas possible" />
      <PageHeader crumbs={[{ label: 'Cuisine', href: urls.board }, { label: 'Pas possible' }]} title="Pas possible" phrase="L’accueil reçoit ton motif et revient vers le client." />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <Facts
          items={[
            { label: 'Prestation', value: order.label },
            { label: 'Quand', value: order.date },
            { label: 'Pour', value: `${order.client}, ${order.people}` },
          ]}
        />
        <TextArea
          label="Pourquoi ce n’est pas possible"
          rows={3}
          autoFocus
          value={form.data.refusalReason}
          error={form.errors.refusalReason}
          hint="Écris-le comme tu le dirais de vive voix."
          onChange={(event) => {
            form.setData('refusalReason', event.target.value)
            form.clearErrors('refusalReason')
          }}
        />
        <FormActions>
          <Button type="submit" variant="danger" loading={form.processing}>
            Envoyer le refus
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.board}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
