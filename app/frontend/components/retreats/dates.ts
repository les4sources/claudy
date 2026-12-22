// Des jours « AAAA-MM-JJ », calculés en UTC : jamais de décalage d'heure d'été.
const WEEKDAYS = ['dimanche', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi']
const MONTHS = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
]

const parse = (day: string) => new Date(`${day}T00:00:00Z`)

export function addDays(day: string, count: number): string {
  const date = parse(day)
  date.setUTCDate(date.getUTCDate() + count)
  return date.toISOString().slice(0, 10)
}

export const weekday = (day: string) => parse(day).getUTCDay()

export function longDay(day: string): string {
  const date = parse(day)
  const number = date.getUTCDate() === 1 ? '1er' : date.getUTCDate()
  return `${WEEKDAYS[date.getUTCDay()]} ${number} ${MONTHS[date.getUTCMonth()]}`
}

export function shortDay(day: string): string {
  const date = parse(day)
  return `${capitalize(WEEKDAYS[date.getUTCDay()].slice(0, 3))} ${date.getUTCDate()}/${date.getUTCMonth() + 1}`
}

export const capitalize = (text: string) => text.charAt(0).toUpperCase() + text.slice(1)

export function monthName(month: string): string {
  return MONTHS[Number(month.slice(5, 7)) - 1]
}

export const monthLabel = (month: string) => `${monthName(month)} ${month.slice(0, 4)}`

export function addMonths(month: string, count: number): string {
  const date = parse(`${month}-01`)
  date.setUTCMonth(date.getUTCMonth() + count)
  return date.toISOString().slice(0, 7)
}

// Les cases d'un mois, semaine commençant le lundi ; `null` avant le 1er.
export function monthDays(month: string): (string | null)[] {
  const first = `${month}-01`
  const blanks = (weekday(first) + 6) % 7
  const days: (string | null)[] = Array.from({ length: blanks }, () => null)
  for (let day = first; day.startsWith(month); day = addDays(day, 1)) days.push(day)
  return days
}

// « 16:00 » → « 16h ».
export const hour = (time: string) => `${Number(time.slice(0, 2))}h`
