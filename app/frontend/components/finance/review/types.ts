import type { LedgerLine } from '../ledger/types'

export type ReviewLine = Omit<LedgerLine, 'balanceCents'> & {
  // La communication du virement, quand le libellé ne la dit pas.
  note: string | null
}

export type ReviewAccount = {
  id: number
  code: string
  label: string
  count: number
  closingCents: number
  detail: string
  // Change dès qu'une ligne arrive sur le compte ou en part.
  stamp: string
  // Ses lignes (GET), « tout est bon » (POST), à relire (DELETE).
  url: string
  done: boolean
  // Arrivées depuis qu'on l'a jugé bon.
  freshIds: number[]
  reviewed: string | null
}

export type AccountLines = { lines: ReviewLine[]; cancelled: { count: number; url: string } | null }

export type PendingLine = {
  id: number
  dateLabel: string
  title: string
  party: string | null
  account: string
  remainingCents: number
  url: string
  form: { entityId: string; consignorId: string; allocateUrl: string }
}

// Le compte à lire ensuite : le premier à relire après celui-ci, sinon le
// premier de la liste.
export function nextToRead(accounts: ReviewAccount[], current: ReviewAccount): ReviewAccount | undefined {
  const left = accounts.filter((account) => !account.done && account.id !== current.id)
  return left.find((account) => account.code > current.code) ?? left[0]
}

// Les comptes de l'écran, plus ceux qu'on a ouverts et qui viennent de se
// vider : la ligne qu'on vient d'en sortir reste sous les yeux.
export function withEmptied(accounts: ReviewAccount[], known: Map<number, ReviewAccount>, open: Set<number>): ReviewAccount[] {
  const here = new Set(accounts.map((account) => account.id))
  const emptied = [...open].flatMap((id) => {
    const account = known.get(id)
    return account && !here.has(id) ? [{ ...account, count: 0, closingCents: 0, stamp: 'vide', freshIds: [] }] : []
  })
  return emptied.length === 0 ? accounts : [...accounts, ...emptied].sort((a, b) => a.code.localeCompare(b.code))
}
