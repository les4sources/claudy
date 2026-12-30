export type LedgerLine = {
  id: number
  entryId: number
  date: string
  dateLabel: string
  reference: string
  url: string
  label: string
  thirdParty: string | null
  team: string | null
  debitCents: number
  creditCents: number
  balanceCents: number
  // Où changer son compte ; `null` : exercice clôturé ou compte de trésorerie.
  changeUrl: string | null
}

export type LedgerAccount = { id: number; code: string; label: string; openingCents: number; closingCents: number; detail: string; lines: LedgerLine[] }

// Ce qui empêche de changer le compte d'une ligne (`reason` vide : rien).
export type Refusal = { reason: string | null; origin: string | null }

// Une ligne partie vers un autre compte pendant qu'on lit celui-ci.
export type MovedLine = { line: LedgerLine; account: { id: string; label: string } }
export type LedgerRow = { line: LedgerLine; moved: MovedLine['account'] | null }

type Placed = { id: number; entryId: number; date: string }

// Les lignes du compte, avec celles qu'on vient d'en sortir à leur place
// d'origine : le regard ne perd pas la ligne qu'il corrige. Une ligne revenue
// au compte reprend sa place normale.
export function withMoved<L extends Placed>(lines: L[], moved: { line: L; account: MovedLine['account'] }[]): { line: L; moved: MovedLine['account'] | null }[] {
  const here = new Set(lines.map((line) => line.id))
  const gone = moved.filter(({ line }) => !here.has(line.id))
  const rows = [...lines.map((line) => ({ line, moved: null as MovedLine['account'] | null })), ...gone.map(({ line, account }) => ({ line, moved: account }))]
  return gone.length === 0 ? rows : rows.sort((a, b) => a.line.date.localeCompare(b.line.date) || a.line.entryId - b.line.entryId || a.line.id - b.line.id)
}
