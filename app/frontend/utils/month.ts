// Les dates d'un calendrier, en texte ISO (`2027-01-14`, `2027-01` pour un
// mois), comme Rails les envoie. Tout se compte en UTC : pas de décalage d'une
// heure au changement d'heure, ni de jour qui glisse avec le fuseau.
const DAY = 86_400_000

export const MONTHS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre']
// Du lundi au dimanche.
export const WEEKDAYS = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche']

const time = (iso: string) => Date.parse(`${iso}T00:00:00Z`)
const parts = (iso: string) => iso.split('-').map(Number)

export const monthOf = (iso: string) => iso.slice(0, 7)
export const addDays = (iso: string, days: number) => new Date(time(iso) + days * DAY).toISOString().slice(0, 10)
export const daysBetween = (from: string, to: string) => Math.round((time(to) - time(from)) / DAY)
// 0 pour lundi, 6 pour dimanche.
export const weekdayOf = (iso: string) => (new Date(time(iso)).getUTCDay() + 6) % 7

export function addMonths(month: string, count: number) {
  const [year, number] = parts(month)
  return new Date(Date.UTC(year, number - 1 + count, 1)).toISOString().slice(0, 7)
}

// Le même jour un autre mois, ou le dernier s'il n'existe pas (31 → 28 février).
export function sameDayIn(iso: string, month: string) {
  const last = addDays(`${addMonths(month, 1)}-01`, -1)
  const wanted = `${month}-${iso.slice(8)}`
  return wanted > last ? last : wanted
}

// Les semaines entières qui couvrent le mois, du lundi au dimanche.
export function monthWeeks(month: string): string[][] {
  const first = `${month}-01`
  const last = addDays(`${addMonths(month, 1)}-01`, -1)
  const start = addDays(first, -weekdayOf(first))
  const count = Math.ceil((daysBetween(start, last) + 1) / 7)
  return Array.from({ length: count }, (_, week) => Array.from({ length: 7 }, (_, day) => addDays(start, week * 7 + day)))
}

const ordinal = (day: number) => (day === 1 ? '1er' : String(day))

export function monthLabel(month: string) {
  const [year, number] = parts(month)
  return `${capital(MONTHS[number - 1])} ${year}`
}

// « Vendredi 8 janvier »
export function dayLabel(iso: string) {
  const [, month, day] = parts(iso)
  return `${capital(WEEKDAYS[weekdayOf(iso)])} ${ordinal(day)} ${MONTHS[month - 1]}`
}

// « du 8 au 10 janvier », « du 30 janvier au 2 février », « le 8 janvier »
export function rangeLabel(from: string, to: string) {
  const [, fromMonth, fromDay] = parts(from)
  const [, toMonth, toDay] = parts(to)
  if (from === to) return `le ${ordinal(fromDay)} ${MONTHS[fromMonth - 1]}`
  const start = fromMonth === toMonth ? ordinal(fromDay) : `${ordinal(fromDay)} ${MONTHS[fromMonth - 1]}`
  return `du ${start} au ${ordinal(toDay)} ${MONTHS[toMonth - 1]}`
}

export const capital = (text: string) => text.charAt(0).toUpperCase() + text.slice(1)
