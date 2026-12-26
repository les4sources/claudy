import type { VisitOptions } from '@inertiajs/core'
import { router } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { keep } from '../../../utils/visits'
import { Button, SearchableSelect } from '../../ui'
import { PartFields, PartsBalance } from './PartFields'
import { anyUnreadable, balance, newPart, partParams, restFor, type Part } from './parts'
import type { AllocationChoices, AllocationLine } from './types'

// Affecter une ligne à la main : une part suffit dans le cas courant,
// « Ajouter une part » répartit. Le même formulaire sur la fiche d'une ligne et
// dans la file (`fromQueue`).
export function AllocationForm({
  line,
  remainingCents,
  choices,
  fromQueue = false,
  visit = {},
  onCancel,
}: {
  line: AllocationLine
  remainingCents: number
  choices: AllocationChoices
  fromQueue?: boolean
  visit?: Omit<VisitOptions, 'method' | 'data'>
  onCancel?: () => void
}) {
  const [parts, setParts] = useState<Part[]>(() => [newPart(line.entityId, remainingCents)])
  const [eventId, setEventId] = useState('')
  const [consignorId, setConsignorId] = useState(line.consignorId)
  const [sending, setSending] = useState(false)

  // Un encaissement affecté au compte artisanat dit à QUI il revient.
  const askConsignor = line.craft && choices.craftAccountId !== null && parts[0].accountId === choices.craftAccountId
  const { exceeds } = balance(parts, remainingCents)
  const blocked = parts.length > 1 && exceeds

  const change = (key: string, patch: Partial<Part>) => setParts((all) => all.map((part) => (part.key === key ? { ...part, ...patch } : part)))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (sending || blocked || anyUnreadable(parts)) return
    const [first, ...others] = parts
    router.post(
      line.allocateUrl,
      {
        cash_allocation: { ...partParams(first), event_id: eventId },
        ...(askConsignor && { consignor_id: consignorId }),
        ...(others.length > 0 && { parts: Object.fromEntries(others.map((part, index) => [String(index), partParams(part)])) }),
        ...(fromQueue && { from_unallocated: '1' }),
      },
      { ...keep, ...visit, onStart: () => setSending(true), onFinish: () => setSending(false) },
    )
  }

  return (
    <form className="ui-bk-alloc" onSubmit={submit} aria-label="Affecter à la main">
      {parts.map((part, index) => (
        <PartFields
          key={part.key}
          part={part}
          choices={choices}
          onChange={(patch) => change(part.key, patch)}
          onRemove={index > 0 ? () => setParts((all) => all.filter(({ key }) => key !== part.key)) : undefined}
          afterAccount={
            index === 0 &&
            askConsignor && (
              <SearchableSelect label="Artisan" clearable options={choices.consignors} value={consignorId} placeholder="Aucun" onChange={setConsignorId} />
            )
          }
          beforeAmount={
            // Rattache une recette (ou son remboursement) à la page comptable
            // de l'événement.
            index === 0 && (
              <SearchableSelect label="Événement" clearable options={choices.events} value={eventId} placeholder="Aucun" onChange={setEventId} />
            )
          }
        />
      ))}
      <div className="ui-bk-inline">
        <Button small variant="ghost" icon="plus" onClick={() => setParts((all) => [...all, newPart(line.entityId, restFor(all, remainingCents))])}>
          Ajouter une part
        </Button>
        <span className="ui-bk-gestures">
          {parts.length > 1 && <PartsBalance parts={parts} total={remainingCents} />}
          {onCancel && (
            <Button small variant="ghost" onClick={onCancel}>
              Annuler
            </Button>
          )}
          <Button small type="submit" variant="primary" loading={sending} disabled={blocked}>
            Confirmer l’affectation
          </Button>
        </span>
      </div>
    </form>
  )
}
