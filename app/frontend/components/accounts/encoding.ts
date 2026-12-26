// La grille d'encodage d'une fiche papier : une case par compte et par article.

export type SheetItem = { id: number; name: string; unit: string; priceCents: number | null }
export type SheetCell = { accountId: number; itemId: number; value: string; locked: boolean }
export type CellValues = Record<string, string>

export const cellKey = (accountId: number, itemId: number) => `${accountId}:${itemId}`

// Comme `Finance::EncodePaperSheet` : « 3 », « 1,5 », « -2 ». Null si la case
// est vide ou ne se lit pas.
export function readCell(text: string): number | null {
  const value = text.trim().replace(',', '.')
  return /^-?\d+(\.\d+)?$/.test(value) ? Number(value) : null
}

export const isUnreadableCell = (text: string) => text.trim() !== '' && readCell(text) === null

// Le total de chaque compte, en centimes : c'est lui qu'on compare à la fiche.
export function columnTotals(values: CellValues, items: SheetItem[], mode: string): Record<number, number> {
  const prices = new Map(items.map((item) => [item.id, item.priceCents ?? 0]))
  const totals: Record<number, number> = {}
  Object.entries(values).forEach(([key, text]) => {
    const value = readCell(text)
    if (value === null) return
    const [accountId, itemId] = key.split(':').map(Number)
    totals[accountId] = (totals[accountId] ?? 0) + Math.round(value * (mode === 'quantity' ? (prices.get(itemId) ?? 0) : 100))
  })
  return totals
}

// Ce qui part à Rails : les cases remplies, et celles qu'on a VIDÉES (leur
// écriture s'efface). Une case restée vide ne part pas : elle peut couvrir une
// ligne reprise sans quantité, qu'un envoi à vide supprimerait.
export function cellsPayload(values: CellValues, before: SheetCell[]): Record<string, Record<string, string>> {
  const known = new Map(before.map((cell) => [cellKey(cell.accountId, cell.itemId), cell]))
  const cells: Record<string, Record<string, string>> = {}
  Object.entries(values).forEach(([key, text]) => {
    const cell = known.get(key)
    if (cell?.locked || (text.trim() === '' && !cell?.value)) return
    const [accountId, itemId] = key.split(':')
    cells[accountId] = { ...cells[accountId], [itemId]: text.trim() }
  })
  return cells
}
