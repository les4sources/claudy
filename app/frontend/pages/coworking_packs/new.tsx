// Vendre un pack de coworking à un client. Le prix vient du barème.
// Rendu par `CoworkingPacksController#new` (`Coworking::PackProps`).
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, ChoiceField, FormActions, FormErrors, PageHeader, SearchableSelect, UnsavedGuard, type SelectOption } from '../../components/ui'

export type Props = {
  customers: SelectOption[]
  packs: SelectOption[]
  paymentMethods: SelectOption[]
  urls: { submit: string; index: string }
}

const LABELS = { base: 'Le pack', customerId: 'Client' }

export default function New({ customers, packs, paymentMethods, urls }: Props) {
  const form = useForm({ customerId: '', daysTotal: String(packs[0].value), paymentMethod: 'card' })
  const errors = form.errors as Record<string, string | undefined>

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.clearErrors()
    if (!form.data.customerId) return form.setError('customerId', 'Choisis un client.')
    form.transform((data) => ({ coworking_pack: { customer_id: data.customerId, days_total: data.daysTotal, payment_method: data.paymentMethod } }))
    form.post(urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title="Nouveau pack de coworking" />
      <PageHeader crumbs={[{ label: 'Coworking', href: urls.index }, { label: 'Nouveau pack' }]} title="Nouveau pack de coworking" />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <SearchableSelect
          label="Client"
          options={customers}
          value={form.data.customerId}
          placeholder="Chercher un client…"
          error={errors.customerId}
          onChange={(value) => {
            form.setData('customerId', value)
            form.clearErrors('customerId')
          }}
        />
        <ChoiceField label="Pack" options={packs} value={form.data.daysTotal} onChange={(value) => form.setData('daysTotal', value)} />
        <ChoiceField
          label="Moyen de paiement"
          options={paymentMethods}
          value={form.data.paymentMethod}
          hint="Virement et liquide créent un paiement en attente sur le pack."
          onChange={(value) => form.setData('paymentMethod', value)}
        />
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Créer le pack
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
