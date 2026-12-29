// Une prestation du formulaire de cuisine : ce qu'on tape, ce qu'elle coûtera,
// ce qui part vers Rails (`Kitchen::GridSubmission` recalcule tout).
import { toCents, isUnreadable, UNREADABLE_AMOUNT } from '../../utils/money'
import type { Day, Kind } from './types'

// L'ordre de la journée, celui des lignes de la grille.
export const MOMENTS = [
  { value: 'matin', label: 'Matin' },
  { value: 'midi', label: 'Midi' },
  { value: 'gouter', label: 'Goûter' },
  { value: 'soir', label: 'Soir' },
] as const
export type Moment = (typeof MOMENTS)[number]['value']

export type Prestation = {
  key: number
  kind: string
  // Les cases cochées de la grille, `2027-01-08|midi`.
  cells: string[]
  // Sans grille (pas de séjour, ou pas ses deux dates) : un service unique.
  moment: string
  date: string
  people: string
  unitPrice: string
  responsibleHumanId: string
  notes: string
  status: string
}

export type Rates = { kinds: Kind[]; gouterCents: number | null; trioCents: number | null }

export const blankPrestation = (key: number): Prestation => ({
  key, kind: '', cells: [], moment: '', date: '', people: '1', unitPrice: '', responsibleHumanId: '', notes: '', status: 'requested',
})

export const cellKey = (day: string, moment: string) => `${day}|${moment}`

// Le petit déjeuner se sert le matin, et lui seul. Le goûter n'existe qu'avec
// des repas : un buffet ou un apéro n'en a pas.
export const momentsFor = (kind: string) =>
  MOMENTS.filter(({ value }) => (kind === 'petit_dejeuner' ? value === 'matin' : value !== 'matin' && (value !== 'gouter' || kind === 'repas')))

// Les cases qui comptent vraiment : celles qu'on voit. Une case cochée puis
// cachée (autre type, autre séjour) ne part pas au serveur dans notre dos.
export function checkedCells(prestation: Prestation, days: Day[]): { day: string; moment: Moment }[] {
  return days.flatMap((day) =>
    momentsFor(prestation.kind)
      .filter((moment) => prestation.cells.includes(cellKey(day.date, moment.value)))
      .map((moment) => ({ day: day.date, moment: moment.value })),
  )
}

export type FillMode = 'all' | 'midi' | 'soir' | 'none'

export function fill(prestation: Prestation, days: Day[], mode: FillMode): string[] {
  if (mode === 'none') return []
  return days.flatMap((day) =>
    momentsFor(prestation.kind)
      .filter((moment) => mode === 'all' || moment.value === mode)
      .map((moment) => cellKey(day.date, moment.value)),
  )
}

// Le même calcul que Rails : une journée dont les trois services sont cochés
// vaut le prix de la formule trio, sauf prix imposé.
export function estimate(prestation: Prestation, days: Day[], rates: Rates): { services: number; cents: number } {
  const people = Math.max(parseInt(prestation.people, 10) || 0, 0)
  const forced = toCents(prestation.unitPrice)
  const rate = (moment: string) =>
    forced ??
    (moment === 'gouter' && prestation.kind === 'repas'
      ? rates.gouterCents
      : rates.kinds.find((kind) => kind.value === prestation.kind)?.rateCents) ??
    0

  if (days.length === 0) return prestation.date ? { services: 1, cents: rate(prestation.moment) * people } : { services: 0, cents: 0 }

  const cells = checkedCells(prestation, days)
  const cents = days.reduce((sum, day) => {
    const moments = cells.filter((cell) => cell.day === day.date)
    if (prestation.kind === 'repas' && forced === null && moments.length === momentsFor('repas').length) return sum + (rates.trioCents ?? 0) * people
    return sum + moments.reduce((total, cell) => total + rate(cell.moment) * people, 0)
  }, 0)
  return { services: cells.length, cents }
}

// Ce qu'on peut dire tout de suite, avant d'envoyer.
export function problems(prestation: Pick<Prestation, 'kind' | 'people' | 'unitPrice'>, prefix = ''): Record<string, string> {
  const found: Record<string, string> = {}
  if (!prestation.kind) found[`${prefix}kind`] = 'Choisis un type de prestation.'
  if (!/^\d+$/.test(prestation.people.trim()) || parseInt(prestation.people, 10) < 1) found[`${prefix}people`] = 'Il faut au moins un convive.'
  if (isUnreadable(prestation.unitPrice)) found[`${prefix}unitPrice`] = UNREADABLE_AMOUNT
  return found
}

// Les champs communs à la saisie et à la modification, comme Rails les attend.
export function toParams(prestation: Omit<Prestation, 'key' | 'cells'>) {
  const cents = toCents(prestation.unitPrice)
  return {
    kind: prestation.kind,
    moment: prestation.moment,
    date: prestation.date,
    people: prestation.people,
    unit_price: cents === null ? '' : (cents / 100).toFixed(2),
    responsible_human_id: prestation.responsibleHumanId,
    notes: prestation.notes,
    status: prestation.status,
  }
}

export function toBlock(prestation: Prestation, days: Day[]) {
  if (days.length === 0) return toParams(prestation)
  const grid: Record<string, Record<string, string>> = {}
  checkedCells(prestation, days).forEach(({ day, moment }) => {
    grid[day] = { ...grid[day], [moment]: '1' }
  })
  return { ...toParams({ ...prestation, moment: '', date: '' }), grid }
}
