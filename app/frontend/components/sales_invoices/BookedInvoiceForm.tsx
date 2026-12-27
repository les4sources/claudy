// La facture d'une réservation : on garde la trace de ce qu'OkiOki a émis. Ni
// tiers ni lignes, la recette arrive au grand livre quand le séjour s'encaisse.
import { useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents, UNREADABLE_AMOUNT } from '../../utils/money'
import { Piece, type PieceDocument } from '../purchase_invoices/Piece'
import { Button, ChoiceField, DateField, FormActions, FormErrors, MoneyField, TextArea, TextField, UnsavedGuard, type SelectOption } from '../ui'
import { LABELS } from './SalesInvoiceForm'

export type BookedInvoiceFormProps = {
  invoice: {
    id: number | null
    title: string
    legalEntityId: string
    number: string
    totalCents: number | null
    issuedOn: string
    notes: string
    allocated: boolean
    document: PieceDocument | null
  }
  choices: { entities: SelectOption[] }
  url: string
  cancelUrl: string
}

export function BookedInvoiceForm({ invoice, choices, url, cancelUrl }: BookedInvoiceFormProps) {
  const form = useForm({
    legalEntityId: invoice.legalEntityId,
    number: invoice.number,
    total: centsToInput(invoice.totalCents),
    issuedOn: invoice.issuedOn,
    notes: invoice.notes,
    file: null as File | null,
  })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (patch: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...patch }))
    form.clearErrors(...([...Object.keys(patch).flatMap((field) => [field, field.replace(/Id$/, '')]), ...('total' in patch ? ['totalCents'] : []), 'base'] as never[]))
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const problems: Record<string, string> = {}
    if (!data.number.trim()) problems.number = 'Tape le numéro de la facture OkiOki.'
    if (isUnreadable(data.total)) problems.totalCents = UNREADABLE_AMOUNT
    else if (!toCents(data.total)) problems.totalCents = 'Tape le montant total de la facture.'
    if (Object.keys(problems).length > 0) {
      form.clearErrors()
      form.setError(problems as never)
      return
    }
    form.transform((all) => ({
      sales_invoice: {
        legal_entity_id: all.legalEntityId,
        number: all.number,
        issued_on: all.issuedOn,
        total: centsToInput(toCents(all.total)),
        notes: all.notes,
        ...(all.file ? { document: all.file } : {}),
      },
    }))
    if (invoice.id === null) form.post(url, { preserveScroll: true })
    else form.patch(url, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-bk-encode" onSubmit={submit} noValidate aria-label={invoice.title}>
        <div className="ui-form">
          <FormErrors errors={errors} labels={LABELS} />
          <ChoiceField label={LABELS.legalEntity} options={choices.entities} value={data.legalEntityId} error={errors.legalEntity} onChange={(legalEntityId) => set({ legalEntityId })} />
          <div className="ui-form-row">
            <TextField label={LABELS.number} required value={data.number} error={errors.number} placeholder="2026-001" autoComplete="off" onChange={(event) => set({ number: event.target.value })} />
            <DateField label={LABELS.issuedOn} required value={data.issuedOn} error={errors.issuedOn} onChange={(event) => set({ issuedOn: event.target.value })} />
          </div>
          <MoneyField
            label="Montant total, TVA comprise"
            required
            value={data.total}
            error={errors.totalCents}
            placeholder="0,00"
            hint="Celui de la facture OkiOki : c’est elle qui fait foi."
            onChange={(event) => set({ total: event.target.value })}
          />
          <TextArea label="Notes" rows={3} value={data.notes} onChange={(event) => set({ notes: event.target.value })} />
          <FormActions>
            <Button type="submit" variant="primary" loading={form.processing}>
              {invoice.id === null ? 'Enregistrer la facture' : 'Enregistrer'}
            </Button>
            <Button variant="ghost" href={cancelUrl}>
              Annuler
            </Button>
          </FormActions>
        </div>
        <div className="ui-bk-piece">
          <Piece document={invoice.document} file={data.file} error={errors.document} accept="application/pdf" label="Le PDF de la facture" onFile={(file) => set({ file })} />
        </div>
      </form>
    </>
  )
}
