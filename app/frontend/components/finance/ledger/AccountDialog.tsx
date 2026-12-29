import { useForm } from '@inertiajs/react'
import { useId, type FormEvent } from 'react'

import { formatCents } from '../../../utils/money'
import { keep } from '../../../utils/visits'
import { Button, Dialog, Notice, SearchableSelect, Skeleton, type SelectOption } from '../../ui'
import type { LedgerLine, Refusal } from './types'
import { useOnDemand } from './useOnDemand'

// Changer le compte d'une ligne. Rails dit d'abord si elle le peut : sinon, la
// fenêtre explique pourquoi et mène à la pièce, sans faire choisir pour rien.
export function AccountDialog({
  line,
  current,
  targets,
  refusal,
  onDone,
  onClose,
}: {
  line: LedgerLine
  // Le compte où elle est maintenant.
  current: { id: string; label: string }
  targets: SelectOption[]
  refusal?: Refusal | null
  onDone: (account: { id: string; label: string }) => void
  onClose: () => void
}) {
  const formId = useId()
  const state = useOnDemand('refusal', 'ligne', line.id)
  const form = useForm({ generalAccountId: '' })
  const error = (form.errors as Record<string, string | undefined>).generalAccountId ?? (form.errors as Record<string, string | undefined>).general_account_id
  const ready = state !== 'loading'
  const refused = state === 'ready' ? refusal?.reason : null
  const amount = line.debitCents > 0 ? `${formatCents(line.debitCents)} au débit` : `${formatCents(line.creditCents)} au crédit`

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const chosen = targets.find((option) => String(option.value) === form.data.generalAccountId)
    if (!chosen || !line.changeUrl) return
    form.transform((data) => ({ general_account_id: data.generalAccountId }))
    form.patch(line.changeUrl, { ...keep, onSuccess: () => onDone({ id: String(chosen.value), label: chosen.label }) })
  }

  return (
    <Dialog
      open
      title="Changer le compte"
      over={`${line.reference} · ${line.dateLabel}`}
      dirty={form.isDirty}
      onClose={onClose}
      footer={
        ready && !refused ? (
          <>
            <Button small variant="primary" type="submit" form={formId} loading={form.processing} disabled={!form.data.generalAccountId}>
              Enregistrer
            </Button>
            <Button small variant="ghost" onClick={onClose}>
              Annuler
            </Button>
          </>
        ) : undefined
      }
    >
      <form id={formId} className="ui-form" onSubmit={submit}>
        <p className="ui-body">
          <strong>{line.label}</strong>, {amount}, aujourd’hui au {current.label}.
        </p>
        {!ready ? (
          <Skeleton lines={2} />
        ) : refused ? (
          <Notice
            tone="todo"
            title="Le compte de cette ligne ne se change pas ici"
            action={
              refusal?.origin ? (
                <Button small href={refusal.origin}>
                  Ouvrir la pièce
                </Button>
              ) : undefined
            }
          >
            {refused}
          </Notice>
        ) : (
          <SearchableSelect
            label="Nouveau compte"
            required
            options={targets.filter((option) => String(option.value) !== current.id)}
            value={form.data.generalAccountId}
            placeholder="Code ou nom…"
            hint="La pièce d’origine change de compte avec la ligne."
            error={error}
            onChange={(value) => form.setData('generalAccountId', value)}
          />
        )}
      </form>
    </Dialog>
  )
}
