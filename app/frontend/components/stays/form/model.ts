// Ce que le formulaire d'un séjour calcule sans Rails : ses colonnes, le passage
// d'une période à l'autre, ce qui manque avant d'envoyer, et ce que Rails attend.
import { isUnreadable, UNREADABLE_AMOUNT } from '../../../utils/money'
import { addDays, daysBetween, weekdayOf, WEEKDAYS } from '../../../utils/month'
import { plural } from '../../../utils/plural'
import { priceParam } from '../../settings/fields'
import { PER_NIGHT, SPACES, type Choice, type Errors, type Hall, type Initial, type Values } from './types'

const LONGEST = 366
const real = (date: string) => /^[12]\d{3}-\d{2}-\d{2}$/.test(date)

export type Dates = Pick<Values, 'arrivalDate' | 'departureDate'>
const span = ({ arrivalDate, departureDate }: Dates) =>
  real(arrivalDate) && real(departureDate) ? daysBetween(arrivalDate, departureDate) : -1

// Les nuits du séjour (pas celle du départ), et ses jours, départ compris.
export const nightsOf = (dates: Dates) => list(dates, span(dates))
export const daysOf = (dates: Dates) => list(dates, span(dates) + 1)
const list = ({ arrivalDate }: Dates, count: number) =>
  count > 0 && count <= LONGEST ? Array.from({ length: count }, (_, index) => addDays(arrivalDate, index)) : []

// « lun 8/3 »
export const shortDate = (iso: string) => `${weekday(iso)} ${Number(iso.slice(8))}/${Number(iso.slice(5, 7))}`
const weekday = (iso: string) => WEEKDAYS[weekdayOf(iso)].slice(0, 3)

export function start({ priceOverrideCents, ...initial }: Initial, priceOverride: string): Values {
  return { ...initial, priceOverride, newCustomer: null, forceAvailability: false, initialPayment: false, initialAmount: null }
}

// Une nouvelle arrivée garde la durée du séjour quand le départ passerait avant.
export function withArrival(values: Values, arrivalDate: string): Partial<Values> {
  const nights = Math.max(1, span(values))
  const departureDate = real(arrivalDate) && (!values.departureDate || values.departureDate < arrivalDate) ? addDays(arrivalDate, nights) : values.departureDate
  return withDates(values, { arrivalDate, departureDate })
}

// Dès que les deux dates sont là, les espaces notés un par un passent dans la
// grille. Ceux d'un autre jour restent en lignes, pour ne rien perdre.
export function withDates(values: Values, dates: Dates): Partial<Values> {
  const days = daysOf(dates)
  if (days.length === 0 || values.halls.length === 0) return dates
  const spaces = [...values.spaces]
  const placed = (hall: Hall) => {
    const row = SPACES.indexOf(hall.kind as never)
    const day = days.indexOf(hall.date)
    if (row < 0 || day < 0 || !hall.period) return false
    spaces[row] = setCell(spaces[row], day, hall.period)
    return true
  }
  return { ...dates, halls: values.halls.filter((hall) => !placed(hall)), spaces }
}

const cells = (row: string[] | undefined, count: number) => Array.from({ length: count }, (_, index) => row?.[index] ?? '')
export const setCell = (row: string[], index: number, value: string) => {
  const next = cells(row, Math.max(row.length, index + 1))
  next[index] = value
  return next
}

// Vendredi et samedi se louent ensemble : cocher l'un coche l'autre, s'il est
// libre. En décocher un ne touche pas à l'autre, l'équipe garde la main.
export function toggleNight(row: string[], index: number, lodging: string, nights: string[], free: boolean[] | undefined): string[] {
  if (row[index] === lodging) return setCell(row, index, '')
  const day = weekdayOf(nights[index])
  const pair = day === 4 ? index + 1 : day === 5 ? index - 1 : -1
  const next = setCell(row, index, lodging)
  return pair >= 0 && pair < nights.length && free?.[pair] !== false ? setCell(next, pair, lodging) : next
}

// Toutes les nuits libres d'un gîte ; déjà toutes prises, on les retire.
export function toggleAllNights(row: string[], lodging: string, nights: string[], free: boolean[] | undefined): string[] {
  const open = nights.map((_, index) => index).filter((index) => free?.[index] !== false)
  const full = open.length > 0 && open.every((index) => row[index] === lodging)
  return nights.map((_, index) => (full ? (row[index] === lodging ? '' : (row[index] ?? '')) : open.includes(index) ? lodging : (row[index] ?? '')))
}

export const PERIODS = [
  { value: 'journee', label: 'Journée', short: 'Jour' },
  { value: 'demi_journee', label: 'Demi-journée', short: '½ jour' },
  { value: 'soiree', label: 'Soirée', short: 'Soir' },
  { value: 'journee_et_soiree', label: 'Journée et soirée', short: 'J + S' },
]
export const nextPeriod = (period: string) => PERIODS[PERIODS.findIndex(({ value }) => value === period) + 1]?.value ?? ''

// « 5 journées, 2 soirées, lun 8/3 au ven 12/3 »
export function spaceSummary(row: string[], days: string[]): string {
  const chosen = days.filter((_, index) => row[index])
  if (chosen.length === 0) return ''
  const count = (...wanted: string[]) => days.filter((_, index) => wanted.includes(row[index])).length
  const parts = [
    [count('journee', 'journee_et_soiree'), 'journée'],
    [count('demi_journee'), 'demi-journée'],
    [count('soiree', 'journee_et_soiree'), 'soirée'],
  ] as [number, string][]
  const [first, last] = [shortDate(chosen[0]), shortDate(chosen[chosen.length - 1])]
  return [...parts.filter(([number]) => number > 0).map(([number, word]) => plural(number, word)), first === last ? first : `${first} au ${last}`].join(', ')
}

// D'où vient le séjour, en un seul choix (Michael, 2026-12-30). Rails garde ses
// deux colonnes, le canal du séjour (`source`) et la plateforme de sa
// réservation (`platform`) : c'est ici qu'on passe de l'un à l'autre.
type Came = Pick<Values, 'source' | 'platform'>
const ORIGINS: (Choice & Came)[] = [
  { value: 'manual', label: 'Claudy', source: 'manual', platform: 'web' },
  { value: 'site', label: 'Site web', source: 'reservation', platform: 'web' },
  { value: 'airbnb', label: 'Airbnb', source: 'ota', platform: 'airbnb' },
  { value: 'bookingdotcom', label: 'Booking.com', source: 'ota', platform: 'bookingdotcom' },
]
// Un séjour sans hébergement ne garde pas sa plateforme : on sait qu'il vient
// de l'une des deux, pas laquelle.
const UNSURE = { value: 'ota', label: 'Airbnb ou Booking' }

// La plateforme d'abord : beaucoup d'anciens séjours Airbnb portent le canal
// « réservation ». Les imports Tally viennent d'un formulaire du site.
export function originOf({ source, platform }: Came): string {
  if (platform === 'airbnb' || platform === 'bookingdotcom') return platform
  return source === 'manual' || source === 'ota' ? source : 'site'
}
export const originChoices = (first: Came): Choice[] => [...ORIGINS.map(({ value, label }) => ({ value, label })), ...(originOf(first) === 'ota' ? [UNSURE] : [])]

// Revenir au choix de départ rend les valeurs d'origine, telles quelles : un
// import Tally ou une plateforme « direct » ne se perd pas en route.
export function withOrigin(first: Came, origin: string): Partial<Values> {
  const { source, platform } = origin === originOf(first) ? first : (ORIGINS.find(({ value }) => value === origin) ?? first)
  return { source, platform }
}

// Un éditeur vidé laisse des balises (« <p><br></p> ») ; une image compte.
export const hasText = (html: string) =>
  /<(img|figure|action-text-attachment)\b/i.test(html) || html.replace(/<[^>]*>|&nbsp;|\s/g, '') !== ''

export const isOutside = (date: string, values: Dates) => {
  const days = daysOf(values)
  return date !== '' && days.length > 0 && !days.includes(date)
}

const positive = (text: string) => Number(text) >= 1
// Ce que lit `Activities::GroupSlot` : « 10h », « 10h30 », « 10:00 ».
const isHour = (text: string) => /^\d{1,2}\s*([h:]\s*(\d{2})?)?$/i.test(text.trim())

// Les nuits choisies alors qu'elles sont déjà prises : à forcer, ou à changer.
export function takenNights(values: Values, freeNights: Record<string, boolean[]>): string[] {
  if (values.roomsMode) return []
  return nightsOf(values).filter((_, index) => values.lodgingNights[index] && freeNights[values.lodgingNights[index]]?.[index] === false)
}

// Ce que Rails écarterait en silence, dit avant d'envoyer.
export function check(values: Values): Errors {
  const errors: Errors = {}
  if (values.newCustomer) {
    if (values.newCustomer.organization && !values.newCustomer.organizationName.trim()) errors.organizationName = 'Écris le nom de l’organisation, ou choisis « Particulier ».'
  } else if (!values.customer) errors.customer = 'Choisis un client, ou crée-le.'
  if (values.departureDate && values.arrivalDate && values.departureDate < values.arrivalDate) errors.departureDate = 'Le départ est avant l’arrivée.'
  if (values.roomsMode && !values.lodgingId) errors.lodgingId = 'Choisis le gîte dont tu réserves des chambres.'
  values.halls.forEach((hall, index) => {
    if (!hall.kind || !hall.date || !hall.period) errors[`halls.${index}`] = 'Il manque l’espace, la date ou la période.'
  })
  values.activities.forEach((activity, index) => {
    if (!positive(activity.participants)) errors[`activities.${index}.participants`] = 'Combien de personnes ?'
    if (activity.availabilityId) return
    if (!activity.experienceId) errors[`activities.${index}.experience`] = 'Choisis une activité.'
    if (!activity.date) errors[`activities.${index}.activityDate`] = 'Choisis un jour.'
    if (!isHour(activity.startsAt)) errors[`activities.${index}.startsAt`] = 'Écris l’heure : 10h, 10h30.'
  })
  values.meals.forEach((meal, index) => {
    if (!meal.kind) errors[`meals.${index}.kind`] = 'Choisis un type.'
    if (!positive(meal.people)) errors[`meals.${index}.people`] = 'Combien de convives ?'
  })
  values.terraces.forEach((terrace, index) => {
    if (!terrace.date) errors[`terraces.${index}.date`] = 'Choisis un jour.'
    if (!positive(terrace.people)) errors[`terraces.${index}.people`] = 'Combien de personnes ?'
  })
  if (isUnreadable(values.priceOverride)) errors.priceOverride = UNREADABLE_AMOUNT
  if (values.initialPayment && isUnreadable(values.initialAmount ?? '')) errors.initialAmount = UNREADABLE_AMOUNT
  return errors
}

// La composition, telle que Rails l'attend : c'est elle qui fait le devis.
export function composition(values: Values, extraId?: number) {
  const nights = nightsOf(values).length
  const days = daysOf(values).length
  return {
    customer_mode: values.newCustomer ? 'new' : 'existing',
    customer_id: values.customer?.id ?? '',
    arrival_date: values.arrivalDate,
    departure_date: values.departureDate,
    adults: values.adults,
    children: values.children,
    dogs_count: values.dogsCount,
    booking_type: values.roomsMode ? 'rooms' : 'lodging',
    ...(values.roomsMode
      ? { lodging_id: values.lodgingId, room_ids: values.roomIds }
      : { lodging_night_ids: cells(values.lodgingNights, nights) }),
    extra_lodging_id: values.extraLodging ? (extraId ?? '') : '',
    space_slots: Object.fromEntries(SPACES.map((key, index) => [key, cells(values.spaces[index], days)])),
    halls: values.halls,
    per_night_resources: Object.fromEntries(PER_NIGHT.map((key, index) => [key, cells(values.nights[index], nights).map((count) => count || '0')])),
    linen_single: values.linenSingle,
    linen_double: values.linenDouble,
    linen_included: values.linenIncluded,
    experiences: values.activities.map(({ availabilityId, experienceId, date, startsAt, participants, status }) =>
      availabilityId ? { availability_id: availabilityId, participants, status } : { experience_id: experienceId, date, starts_at: startsAt, participants, status },
    ),
    meals: values.meals,
    terrasses: values.terraces,
  }
}

export function toParams(values: Values, { extraId, deposit, creating }: { extraId?: number; deposit: string; creating: boolean }) {
  const person = values.newCustomer
  return {
    ...composition(values, extraId),
    new_customer: person && {
      first_name: person.firstName,
      last_name: person.lastName,
      email: person.email,
      phone: person.phone,
      customer_type: person.organization ? 'organization' : 'individual',
      organization_name: person.organization ? person.organizationName : '',
    },
    arrival_time: values.arrivalTime,
    departure_time: values.departureTime,
    group_name: values.groupName,
    category: values.category,
    spaces_note: values.spacesNote,
    source: values.source,
    platform: values.platform,
    status: values.status,
    force_availability: values.forceAvailability,
    internal_notes: values.internalNotes,
    public_notes: values.publicNotes,
    price_override: priceParam(values.priceOverride),
    invoice_status: values.invoiceStatus,
    ...(creating && { create_initial_payment: values.initialPayment, initial_payment_amount: priceParam(values.initialAmount ?? deposit) }),
  }
}
