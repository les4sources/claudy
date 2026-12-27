// La VENTILATION d'une facture d'achat ou de vente, calculée pendant qu'on tape. Les mêmes
// règles que `PurchaseInvoice#compute_vat` et `SalesInvoice#compute_vat`, qui ont le dernier mot : la TVA se
// calcule taux par taux sur la somme des bases, comme le fournisseur l'a fait.
import { centsToInput, toCents } from '../../utils/money'

export type InvoiceLine = {
  key: string
  // null = une ligne ajoutée, pas encore enregistrée.
  id: number | null
  accountId: string
  teamId: string
  label: string
  // Tel que tapé : HTVA, ou TVA comprise quand toute la facture l'est.
  amount: string
  vatRate: string
}

export const DEFAULT_VAT_RATE = '21'

let added = 0
export const blankLine = (vatRate = DEFAULT_VAT_RATE): InvoiceLine => ({ key: `ajout-${(added += 1)}`, id: null, accountId: '', teamId: '', label: '', amount: '', vatRate })

// Une ligne ajoutée où rien n'est tapé ne part pas : la facture s'enregistre
// aussi sans ventilation, on la complète plus tard.
export const isEmpty = (line: InvoiceLine) => line.id === null && !line.accountId && !line.label.trim() && !line.amount.trim()

// La TVA d'un montant HTVA (ajoutée) ou TVA comprise (extraite), arrondie au
// cent loin de zéro comme Ruby : 127,78 € TVAC à 6 % → 7,23 €.
export function vatOf(cents: number, rate: number, included: boolean): number {
  return Math.sign(cents) * Math.round((Math.abs(cents) * rate) / (included ? 100 + rate : 100)) || 0
}

export type Allocation = { netCents: number; vatCents: number; remainingCents: number }

export function allocate(lines: InvoiceLine[], included: boolean, totalCents: number): Allocation {
  const bases = new Map<number, number>()
  lines.forEach((line) => {
    const rate = Number(line.vatRate)
    bases.set(rate, (bases.get(rate) ?? 0) + (toCents(line.amount) ?? 0))
  })
  let netCents = 0
  let vatCents = 0
  bases.forEach((base, rate) => {
    const vat = vatOf(base, rate, included)
    vatCents += vat
    netCents += included ? base - vat : base
  })
  return { netCents, vatCents, remainingCents: totalCents - netCents - vatCents }
}

// HTVA ↔ TVA comprise : les montants déjà tapés se convertissent, la
// ventilation reste la même.
export function convert(line: InvoiceLine, included: boolean): InvoiceLine {
  const cents = toCents(line.amount)
  if (!cents) return line
  const rate = Number(line.vatRate)
  return { ...line, amount: centsToInput(included ? cents + vatOf(cents, rate, false) : cents - vatOf(cents, rate, true)) }
}
