import type { ReactNode } from 'react'

import { formatCents } from '../../../utils/money'
import { Button, MoneyField, SearchableSelect } from '../../ui'
import { balance, type Part, type PartChoices } from './parts'

// Une part : son compte, son pôle, son entité, son montant. Aucun compte n'est
// proposé d'office : une affectation naît d'un geste humain. Seule l'entité est
// préremplie, celle du compte de la ligne.
export function PartFields({
  part,
  choices,
  onChange,
  onRemove,
  afterAccount,
  beforeAmount,
}: {
  part: Part
  choices: PartChoices
  onChange: (change: Partial<Part>) => void
  onRemove?: () => void
  afterAccount?: ReactNode
  beforeAmount?: ReactNode
}) {
  return (
    <div className="ui-bk-part" role="group" aria-label="Part">
      <SearchableSelect
        label="Compte"
        required
        options={choices.accounts}
        value={part.accountId}
        placeholder="Chercher un compte…"
        onChange={(accountId) => onChange({ accountId })}
      />
      {afterAccount}
      <SearchableSelect
        label="Pôle"
        clearable
        options={choices.teams}
        value={part.teamId}
        placeholder="Non affecté"
        onChange={(teamId) => onChange({ teamId })}
      />
      <SearchableSelect
        label="Entité"
        required
        options={choices.entities}
        value={part.entityId}
        placeholder="Chercher une entité…"
        onChange={(entityId) => onChange({ entityId })}
      />
      {beforeAmount}
      <MoneyField label="Montant" required value={part.amount} onChange={(event) => onChange({ amount: event.target.value })} />
      {onRemove && (
        <Button small variant="ghost" onClick={onRemove}>
          Retirer
        </Button>
      )}
      {part.document && <p className="ui-hint ui-bk-part-n">Rapproche {part.document}. La retirer défait ce rapprochement.</p>}
    </div>
  )
}

// « Reste 20,00 € à affecter » : se recalcule à la frappe.
export function PartsBalance({ parts, total }: { parts: Part[]; total: number }) {
  const { rest, exceeds, over } = balance(parts, total)
  return (
    <p className={`ui-bk-rest ${exceeds ? 'is-over' : rest === 0 ? 'is-done' : ''}`} role="status">
      {exceeds ? `Les parts dépassent la ligne de ${formatCents(over)}` : rest === 0 ? 'Tout est réparti' : `Reste ${formatCents(rest)} à affecter`}
    </p>
  )
}
