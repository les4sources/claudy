import { parts, type Detail, type Part } from './Amount'
import { centsToInput, isUnreadable, toCents } from '../../utils/money'

export type BudgetRow = { key: string; code: string; name: string; expense: boolean; referenceCents: number; budgetCents: number | null; detail: string }
export type Totals = { revenue: number; expense: number; net: number }
export type NewLine = { teamId: string; accountId: string; amount: string }
// Ce qui a été tapé et pas encore enregistré, par clé de ligne (« pôle-compte »).
export type Draft = { amounts: Record<string, string>; line: NewLine }

export const EMPTY_LINE: NewLine = { teamId: '', accountId: '', amount: '' }
export const EMPTY_DRAFT: Draft = { amounts: {}, line: EMPTY_LINE }

export const typed = (row: BudgetRow, draft: Draft) => draft.amounts[row.key] ?? centsToInput(row.budgetCents)
export const isTouched = ({ amounts, line }: Draft) => Object.keys(amounts).length > 0 || Boolean(line.teamId || line.accountId || line.amount.trim())

// Une case vide ou illisible compte pour zéro.
export function totalsOf(rows: BudgetRow[], centsOf: (row: BudgetRow) => number | null): Totals {
  const sum = (expense: boolean) => rows.filter((row) => row.expense === expense).reduce((total, row) => total + (centsOf(row) ?? 0), 0)
  const [revenue, expense] = [sum(false), sum(true)]
  return { revenue, expense, net: revenue - expense }
}

type Group = { name: string; rows: BudgetRow[] }

// Un total de la feuille, pôle par pôle puis compte par compte. Un résultat
// retranche ses charges. `open` : une ligne du réel s'ouvre sur ses écritures.
export function totalDetail(title: string, groups: Group[], kind: keyof Totals, centsOf: (row: BudgetRow) => number | null, open = false): Detail {
  const ofGroup = (group: Group) => {
    const rows = group.rows.filter((row) => kind === 'net' || row.expense === (kind === 'expense'))
    return parts(group.name, rows.map((row): Part => [`${row.code} ${row.name}`, centsOf(row) ?? 0, open ? row.detail : null, kind === 'net' && row.expense ? 'minus' : undefined]), title)
  }
  if (groups.length === 1) return { ...ofGroup(groups[0]), title }
  return parts(title, groups.map((group) => [group.name, totalsOf(group.rows, centsOf)[kind], ofGroup(group)]), 'Pôle par pôle')
}

export type LineErrors = { account?: string; amount?: string }

// Une ligne ajoutée est complète, ou elle n'est pas commencée.
export function lineErrors({ teamId, accountId, amount }: NewLine): LineErrors {
  if (!teamId && !accountId && !amount.trim()) return {}
  return { account: accountId ? undefined : 'Choisis un compte.', amount: amount.trim() ? undefined : 'Écris un montant.' }
}

// Toute la feuille part d'un coup : une case vidée retire sa ligne, et un
// brouillon s'enregistre tel qu'il est proposé. `null` : une case est illisible.
export function budgetPayload(rows: BudgetRow[], draft: Draft) {
  const texts = rows.map((row) => [row.key, typed(row, draft)] as const)
  if ([...texts.map(([, text]) => text), draft.line.amount].some(isUnreadable)) return null
  const { teamId, accountId, amount } = draft.line
  return {
    amounts: Object.fromEntries(texts.map(([key, text]) => [key, centsToInput(toCents(text))])),
    ...(accountId && { new_line: { team_id: teamId, general_account_id: accountId, amount: centsToInput(toCents(amount)) } }),
  }
}
