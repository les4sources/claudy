// Les lignes d'une note de frais pendant la saisie : ce qu'on tape, ce qu'une
// ligne neuve reprend de la précédente, et le total en direct.
import { toCents } from '../../utils/money'

export type SavedReceipt = { name: string; url: string } | null

export type ReportLine = {
  // Clé stable à l'écran, y compris pour une ligne pas encore enregistrée.
  key: string
  id: number | null
  spentOn: string
  label: string
  supplierName: string
  amount: string
  distance: string
  // Indemnité figée sur la ligne ; null = celle du jour, posée à l'enregistrement.
  rateCents: number | null
  teamId: string
  docKind: string
  receiptOnPaper: boolean
  receipt: SavedReceipt
  // Le fichier choisi, pas encore envoyé.
  file: File | null
}

let counter = 0
export const newKey = () => `neuve-${++counter}`

// Six dépenses d'une même feuille tombent presque toujours le même jour et dans
// le même pôle : la ligne ajoutée les reprend.
export function blankLine(today: string, previous?: ReportLine): ReportLine {
  return {
    key: newKey(),
    id: null,
    spentOn: previous?.spentOn || today,
    label: '',
    supplierName: '',
    amount: '',
    distance: '',
    rateCents: null,
    teamId: previous?.teamId ?? '',
    docKind: '',
    receiptOnPaper: false,
    receipt: null,
    file: null,
  }
}

// Le trajet qui revient chaque semaine : tout est repris, sauf le ticket (un
// second ticket n'est pas le même) et l'indemnité, relue au barème du jour.
export function duplicate(lines: ReportLine[], index: number): ReportLine[] {
  const copy: ReportLine = { ...lines[index], key: newKey(), id: null, rateCents: null, receipt: null, file: null }
  return [...lines.slice(0, index + 1), copy, ...lines.slice(index + 1)]
}

// « 84 », « 12,5 », « 12.5 » ; null = ce n'est pas un nombre de kilomètres.
export function toKm(text: string): number | null {
  const cleaned = text.replace(/[\s\u00a0\u202f]/g, '').replace(',', '.')
  return /^\d+(\.\d+)?$/.test(cleaned) ? parseFloat(cleaned) : null
}

export function lineCents(line: ReportLine, mileage: boolean, currentRate: number): number {
  if (!mileage) return toCents(line.amount) ?? 0
  return Math.round((toKm(line.distance) ?? 0) * (line.rateCents ?? currentRate))
}

export const totalCents = (lines: ReportLine[], mileage: boolean, currentRate: number) =>
  lines.reduce((sum, line) => sum + lineCents(line, mileage, currentRate), 0)

// Rien de tapé : la ligne ne part pas, elle n'est pas une erreur.
export const isEmpty = (line: ReportLine) =>
  line.id === null && [line.label, line.supplierName, line.amount, line.distance].every((text) => text.trim() === '') && !line.file
