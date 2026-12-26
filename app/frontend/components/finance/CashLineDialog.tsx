import { useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../utils/money'
import { keep } from '../../utils/visits'
import { Button, Dialog, FormErrors, TextField } from '../ui'
import { CashLineFields, cashLineParams, type Motif } from './CashLineFields'

export type EditableLine = {
  id: number
  date: string
  label: string
  fields: { entryDate: string; amountCents: number; motifId: string; label: string; notes: string }
  urls: { update: string; exclude: string }
}

// Corriger ou retirer une ligne de la feuille. Les deux gestes contre-passent
// l'écriture ; un refus se lit ici, la fenêtre reste ouverte.
export function CashLineDialog({ line, motifs, scope, onClose }: { line: EditableLine; motifs: Motif[]; scope: Record<string, string | number>; onClose: () => void }) {
  const { amountCents, ...fields } = line.fields
  const form = useForm({ ...fields, amount: centsToInput(amountCents) })
  const removal = useForm({ reason: '' })
  const errors = { ...form.errors, ...removal.errors } as Record<string, string | undefined>

  const correct = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(form.data.amount)) return
    removal.clearErrors()
    form.transform((all) => ({ ...scope, cash_line: cashLineParams(all, centsToInput(toCents(all.amount))) }))
    form.patch(line.urls.update, { ...keep, onSuccess: onClose })
  }

  const remove = (event: FormEvent) => {
    event.preventDefault()
    form.clearErrors()
    removal.transform((all) => ({ ...scope, reason: all.reason }))
    removal.post(line.urls.exclude, { ...keep, onSuccess: onClose })
  }

  return (
    <Dialog open title="Corriger la ligne" over={line.date} onClose={onClose} dirty={form.isDirty || removal.isDirty}>
      <div className="ui-stack">
        <form className="ui-form" onSubmit={correct}>
          <FormErrors errors={errors} labels={{ base: 'La ligne' }} />
          <CashLineFields line={form.data} motifs={motifs} onChange={(change) => form.setData((before) => ({ ...before, ...change }))} />
          <p className="ui-hint">L’écriture est contre-passée puis repassée : les deux restent lisibles au grand livre.</p>
          <div className="ui-form-act">
            <Button type="submit" variant="primary" loading={form.processing}>
              Enregistrer la correction
            </Button>
            <Button variant="ghost" onClick={onClose}>
              Annuler
            </Button>
          </div>
        </form>
        <form className="ui-form ui-bk-remove" onSubmit={remove}>
          <h3 className="ui-h3">Retirer la ligne</h3>
          <p className="ui-hint">Une saisie en double, une erreur de caisse : la ligne sort de la feuille avec son motif, sans être détruite.</p>
          <TextField
            label="Motif du retrait"
            required
            placeholder="Saisie en double…"
            value={removal.data.reason}
            onChange={(event) => removal.setData('reason', event.target.value)}
          />
          <div className="ui-form-act">
            <Button type="submit" variant="danger" loading={removal.processing}>
              Retirer la ligne
            </Button>
          </div>
        </form>
      </div>
    </Dialog>
  )
}
