import { useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../../utils/money'
import { keep } from '../../../utils/visits'
import { Button, Card, MoneyField, SearchableSelect, type SelectOption } from '../../ui'

export type SalesInvoiceChoices = { options: SelectOption[]; proposedId: string; url: string }

// Rapprocher une facture de vente choisie à la main (Michael, 2026-10-30). Une
// facture payée en deux virements s'encaisse deux fois ; un virement qui solde
// deux factures se rapproche de l'une puis de l'autre. Une ligne sortante
// rembourse une note de crédit.
export function SalesInvoiceChoice({ choices, remainingCents }: { choices: SalesInvoiceChoices; remainingCents: number }) {
  const incoming = remainingCents > 0
  const form = useForm({ invoiceId: choices.proposedId, amount: '' })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(form.data.amount)) return
    form.transform((all) => ({ sales_invoice_id: all.invoiceId, amount: centsToInput(toCents(all.amount)) }))
    form.post(choices.url, keep)
  }

  return (
    <Card
      title={incoming ? 'Encaisser une facture de vente' : 'Rembourser une note de crédit'}
      sub={
        <>
          {incoming
            ? 'Une facture passée au journal Ventes s’impute sur le 400000 de son client ; celle d’un séjour ventile la recette du séjour. Sans montant, ce qui reste dû, dans la limite de la ligne.'
            : 'La note de crédit s’impute sur le 400000 du client : la ligne la rembourse.'}
          {choices.proposedId && ` La facture #${choices.proposedId} est proposée d’après la communication, le montant ou l’IBAN.`}
        </>
      }
    >
      <form className="ui-bk-pick" onSubmit={submit}>
        <SearchableSelect
          label="Facture"
          required
          options={choices.options}
          value={form.data.invoiceId}
          placeholder="Numéro ou client…"
          onChange={(id) => form.setData('invoiceId', id)}
        />
        <MoneyField label="Montant" placeholder={centsToInput(Math.abs(remainingCents))} value={form.data.amount} onChange={(event) => form.setData('amount', event.target.value)} />
        <Button small type="submit" loading={form.processing}>
          {incoming ? 'Encaisser' : 'Rembourser'}
        </Button>
      </form>
    </Card>
  )
}
