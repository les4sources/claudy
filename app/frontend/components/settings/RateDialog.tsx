// Changer un tarif, tout de suite ou à une date (`Rates::UpdateAmount`), et relire
// ses anciens prix. La fenêtre reste ouverte tant que Rails refuse.
import { useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput } from '../../utils/money'
import { Button, DateField, Dialog, Disclosure, MoneyField, TextField } from '../ui'
import { priceError, priceParam } from './fields'

export type Rate = {
  id: number
  label: string
  key: string
  url: string
  percent: boolean
  amountCents: number
  versions: { id: number; amount: string; period: string; note: string | null }[]
  upcoming: string | null
}

export function RateDialog({ rate, onClose }: { rate: Rate; onClose: () => void }) {
  // Un pourcentage se garde tel quel, un prix en centimes.
  const form = useForm({ amount: rate.percent ? String(rate.amountCents) : centsToInput(rate.amountCents), activeFrom: '' })
  const { data, errors } = form

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const problem = rate.percent ? (/^\d+$/.test(data.amount.trim()) ? undefined : 'Écris un nombre entier.') : priceError(data.amount, { required: true })
    if (problem) return form.setError('amount', problem)
    form.transform(({ amount, activeFrom }) => ({ rate: { amount: rate.percent ? amount.trim() : priceParam(amount), active_from: activeFrom } }) as never)
    form.patch(rate.url, { preserveScroll: true, preserveState: true, onSuccess: onClose })
  }
  const amount = { value: data.amount, error: errors.amount, onChange: (event: { target: { value: string } }) => form.setData('amount', event.target.value) }

  return (
    <Dialog
      open
      onClose={onClose}
      title={rate.label}
      footer={
        <>
          <Button variant="primary" type="submit" form="rate-form" loading={form.processing}>
            Enregistrer
          </Button>
          <Button onClick={onClose}>Annuler</Button>
        </>
      }
    >
      <form id="rate-form" className="ui-stack" onSubmit={submit} noValidate>
        <div className="ui-form-row">
          {rate.percent ? <TextField label="Taux (%)" inputMode="numeric" data-autofocus {...amount} /> : <MoneyField label="Montant" data-autofocus {...amount} />}
          <DateField label="À partir du" hint="Vide : dès aujourd’hui. Une date à venir garde le prix actuel jusque-là." value={data.activeFrom} onChange={(event) => form.setData('activeFrom', event.target.value)} />
        </div>
        {rate.versions.length > 0 && (
          <Disclosure summary="Historique" count={rate.versions.length}>
            <ul className="ui-set-versions">
              {rate.versions.map((version) => (
                <li key={version.id}>
                  <b>{version.amount}</b> {version.period}
                  {version.note && <span className="ui-muted"> ({version.note})</span>}
                </li>
              ))}
            </ul>
          </Disclosure>
        )}
      </form>
    </Dialog>
  )
}
