import type { SelectOption } from '../../ui'
import { centsToInput, isUnreadable, toCents } from '../../../utils/money'

// Répartir une ligne de trésorerie en parts : un virement paie souvent
// plusieurs choses (une nuitée et le bar). Tout part en une requête, et le
// serveur enregistre toutes les parts ou aucune.
export type Part = { key: string; id?: number; accountId: string; teamId: string; entityId: string; amount: string; document?: string | null }

export type PartChoices = { accounts: SelectOption[]; teams: SelectOption[]; entities: SelectOption[] }

export const newPart = (entityId: string, cents: number | null): Part => ({
  key: `n${Math.random().toString(36).slice(2, 8)}`,
  accountId: '',
  teamId: '',
  entityId,
  amount: centsToInput(cents),
})

const sameSign = (a: number, b: number) => a !== 0 && a > 0 === b > 0

// Où en est la répartition de `total` (négatif pour une sortie) ? `over` : de
// combien les parts dépassent, 0 si elles tiennent.
export function balance(parts: Pick<Part, 'amount'>[], total: number) {
  const typed = parts.reduce((sum, part) => sum + (toCents(part.amount) ?? 0), 0)
  const rest = total - typed
  const exceeds = Math.abs(typed) > Math.abs(total) || (rest !== 0 && !sameSign(rest, total))
  return { rest, exceeds, over: exceeds ? Math.abs(Math.abs(typed) - Math.abs(total)) : 0 }
}

// Ce qu'une nouvelle part propose : ce qui reste, presque toujours ce qu'on
// vient y mettre.
export function restFor(parts: Pick<Part, 'amount'>[], total: number): number | null {
  const { rest } = balance(parts, total)
  return sameSign(rest, total) ? rest : null
}

export const anyUnreadable = (parts: Pick<Part, 'amount'>[]) => parts.some((part) => isUnreadable(part.amount))

// Ce que Rails lit d'une part. Le montant repart en « 1234,50 », sans espace.
export const partParams = (part: Part) => ({
  ...(part.id ? { id: part.id } : {}),
  general_account_id: part.accountId,
  team_id: part.teamId,
  legal_entity_id: part.entityId,
  amount: centsToInput(toCents(part.amount)),
})
