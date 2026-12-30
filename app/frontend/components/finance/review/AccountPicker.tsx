import { router } from '@inertiajs/react'
import { useEffect, useRef, useState, type FormEvent, type ReactNode } from 'react'

import { keep } from '../../../utils/visits'
import { Button, Notice, SearchableSelect, type SelectOption } from '../../ui'
import type { Refusal } from '../ledger/types'
import { useOnDemand } from '../ledger/useOnDemand'

type Target = { id: string; label: string }

// Choisir le compte d'une ligne sous elle, au clavier : taper, Entrée pour
// choisir, Entrée pour valider, Échap pour renoncer.
function PickerForm({
  method,
  url,
  data,
  targets,
  submitLabel,
  hint,
  aside,
  onDone,
  onClose,
}: {
  method: 'patch' | 'post'
  url: string
  data: (accountId: string) => Record<string, string | Record<string, string>>
  targets: SelectOption[]
  submitLabel: string
  hint: string
  aside?: ReactNode
  onDone: (account: Target) => void
  onClose: () => void
}) {
  const [accountId, setAccountId] = useState('')
  const [error, setError] = useState<string>()
  const [sending, setSending] = useState(false)
  const form = useRef<HTMLFormElement>(null)
  useEffect(() => form.current?.querySelector('input')?.focus(), [])

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const chosen = targets.find((option) => String(option.value) === accountId)
    if (!chosen || sending) return
    router.visit(url, {
      ...keep,
      method,
      data: data(accountId),
      only: ['review'],
      onStart: () => setSending(true),
      onFinish: () => setSending(false),
      onError: (errors) => setError(Object.values(errors)[0]),
      onSuccess: () => onDone({ id: accountId, label: chosen.label }),
    })
  }

  return (
    <form
      ref={form}
      className="ui-bk-pickacc"
      aria-label={submitLabel}
      onSubmit={submit}
      onKeyDown={(event) => {
        // La liste ouverte prend le premier Échap pour elle.
        if (event.key === 'Escape' && !event.defaultPrevented) onClose()
      }}
    >
      <SearchableSelect
        label="Nouveau compte"
        required
        options={targets}
        value={accountId}
        placeholder="Code ou nom…"
        hint={hint}
        error={error}
        onChange={(value) => {
          setAccountId(value)
          setError(undefined)
        }}
      />
      <span className="ui-bk-gestures">
        <Button small variant="primary" type="submit" loading={sending} disabled={!accountId}>
          {submitLabel}
        </Button>
        <Button small variant="ghost" onClick={onClose}>
          Annuler
        </Button>
        {aside}
      </span>
    </form>
  )
}

// Une ligne déjà au grand livre. Rails dit pendant ce temps si elle peut
// changer de compte ; sinon, pourquoi, et où aller.
export function ChangeAccount({
  line,
  current,
  targets,
  refusal,
  onDone,
  onClose,
}: {
  line: { id: number; changeUrl: string }
  current: string
  targets: SelectOption[]
  refusal?: Refusal | null
  onDone: (account: Target) => void
  onClose: () => void
}) {
  const state = useOnDemand('refusal', 'ligne', line.id)
  const reason = state === 'ready' ? refusal?.reason : null
  if (reason) {
    return (
      <Notice
        tone="todo"
        title="Le compte de cette ligne ne se change pas ici"
        action={
          <span className="ui-bk-gestures">
            {refusal?.origin && (
              <Button small href={refusal.origin}>
                Ouvrir la pièce
              </Button>
            )}
            <Button small variant="ghost" onClick={onClose}>
              Fermer
            </Button>
          </span>
        }
      >
        {reason}
      </Notice>
    )
  }
  return (
    <PickerForm
      method="patch"
      url={line.changeUrl}
      data={(accountId) => ({ general_account_id: accountId })}
      targets={targets.filter((option) => String(option.value) !== current)}
      submitLabel="Changer le compte"
      hint="La pièce d’origine change de compte avec la ligne."
      onDone={onDone}
      onClose={onClose}
    />
  )
}

// Une ligne de banque ou de caisse que personne n'a encore affectée : tout ce
// qu'elle porte va au compte choisi, et elle se comptabilise.
export function AssignAccount({
  line,
  amount,
  targets,
  onClose,
}: {
  line: { url: string; form: { entityId: string; consignorId: string; allocateUrl: string } }
  amount: string
  targets: SelectOption[]
  onClose: () => void
}) {
  return (
    <PickerForm
      method="post"
      url={line.form.allocateUrl}
      data={(accountId) => ({ cash_allocation: { general_account_id: accountId, legal_entity_id: line.form.entityId, amount }, consignor_id: line.form.consignorId })}
      targets={targets}
      submitLabel="Affecter"
      hint="Elle paie une facture ou un séjour, ou plusieurs choses ? Ouvre plutôt sa fiche."
      aside={
        <Button small variant="ghost" href={line.url}>
          Ouvrir sa fiche
        </Button>
      }
      onDone={onClose}
      onClose={onClose}
    />
  )
}
