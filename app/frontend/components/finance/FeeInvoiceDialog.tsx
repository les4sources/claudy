import { useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../utils/money'
import { keep } from '../../utils/visits'
import { Button, Dialog, FileField, FormErrors, MoneyField, TextField } from '../ui'

export type FeeMonth = {
  key: string
  accountKey: string
  month: string
  monthLabel: string
  label: string
  basisLabel: string
  countedCents: number
  detail: string
  declaredCents: number | null
  fetched: boolean
  gapCents: number | null
  hasGap: boolean
  reference: string
  documentUrl: string | null
  removeUrl: string | null
}

// Déposer la facture mensuelle de Stripe. Aucune écriture n'en découle : on
// archive la pièce, et l'écart avec ce que Claudy a compté se lit dans le tableau.
export function FeeInvoiceDialog({ row, url, onClose }: { row: FeeMonth; url: string; onClose: () => void }) {
  const form = useForm({ document: null as File | null, declaredFee: centsToInput(row.declaredCents), reference: row.reference })
  const errors = form.errors as Record<string, string | undefined>

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(form.data.declaredFee)) return
    form.transform(({ document, declaredFee, reference }) => ({
      account_key: row.accountKey,
      period_month: row.month,
      // Sans fichier choisi, la clé ne part pas : elle effacerait la pièce.
      stripe_fee_invoice: { ...(document && { document }), declared_fee: centsToInput(toCents(declaredFee)).replace(',', '.'), reference },
    }))
    form.post(url, { ...keep, onSuccess: onClose })
  }

  return (
    <Dialog open title="Déposer le justificatif" over={`${row.label}, ${row.monthLabel}`} onClose={onClose} dirty={form.isDirty}>
      <form className="ui-form" onSubmit={submit}>
        <FormErrors errors={errors} labels={{ document: 'PDF', declaredFee: 'Montant déclaré', reference: 'Référence', base: 'Le justificatif', periodMonth: 'Le mois', accountKey: 'Le compte' }} />
        <FileField label="PDF de la facture Stripe" accept="application/pdf" error={errors.document} onFiles={([file]) => form.setData('document', file ?? null)} />
        <MoneyField
          label="Montant déclaré"
          value={form.data.declaredFee}
          placeholder="124,30"
          hint={row.fetched ? 'Montant relevé chez Stripe : corrige-le s’il diffère du PDF.' : undefined}
          error={errors.declaredFee}
          onChange={(event) => form.setData('declaredFee', event.target.value)}
        />
        <TextField label="Référence Stripe (facultatif)" value={form.data.reference} error={errors.reference} onChange={(event) => form.setData('reference', event.target.value)} />
        <div className="ui-form-act">
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer
          </Button>
          <Button variant="ghost" onClick={onClose}>
            Annuler
          </Button>
        </div>
      </form>
    </Dialog>
  )
}
