import { toCents } from '../../../utils/money'

// Une ligne du formulaire d'opération diverse, telle qu'on la tape.
export type FormLine = {
  accountId: string
  debit: string
  credit: string
  thirdPartyId: string
  teamId: string
  label: string
}

// Les totaux qui disent si l'opération tient : autant au débit qu'au crédit.
// Un montant illisible compte pour rien ici ; il est refusé à l'envoi.
export function balanceOf(lines: FormLine[]) {
  const debitCents = lines.reduce((sum, line) => sum + Math.max(toCents(line.debit) ?? 0, 0), 0)
  const creditCents = lines.reduce((sum, line) => sum + Math.max(toCents(line.credit) ?? 0, 0), 0)
  return { debitCents, creditCents, balanced: debitCents === creditCents }
}

// « 2026-12-31 » → « 31 décembre 2026 » : le mois toujours en toutes lettres.
export function longDate(iso: string): string {
  const [year, month, day] = iso.split('-').map(Number)
  if (!year || !month || !day) return iso
  return new Date(year, month - 1, day).toLocaleDateString('fr-BE', { day: 'numeric', month: 'long', year: 'numeric' })
}
