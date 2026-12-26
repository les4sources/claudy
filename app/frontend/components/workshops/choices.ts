import { fits, placeFree, type DayState } from '../retreats/choices'
import { addDays, weekday } from '../retreats/dates'
import type { Lodging } from '../retreats/types'
import type { Catalog, ContactFields, Formula, Hall, StayChoices } from './types'

// Les règles du formulaire des stages côté page. Le serveur les revérifie toutes
// (`Workshops::Selection`) : ici elles servent à ne rien proposer d'impossible.

export const EMPTY_CONTACT: ContactFields = {
  organization: '', organizerType: '', firstName: '', lastName: '', email: '', phone: '', project: '', recurring: '', shuttle: false,
  invoiceRequested: false, billingName: '', billingVat: '', billingNoVat: false,
  billingAddress: '', billingZip: '', billingCity: '', billingCountry: 'BE',
}

const FRIDAY = 5
const SATURDAY = 6

export const findFormula = (catalog: Catalog, id: string): Formula =>
  catalog.formulas.find((formula) => formula.id === id) ?? catalog.formulas[0]

export const nightsOf = (catalog: Catalog, choices: StayChoices): number => findFormula(catalog, choices.formula).nights ?? choices.nights

// Un groupe qui arrive un vendredi : gîte dès 16h, salle dès 18h, soirées comprises.
export function fridayArrival(catalog: Catalog, choices: StayChoices): boolean {
  if (nightsOf(catalog, choices) === 0) return false
  if (choices.arrival) return weekday(choices.arrival) === FRIDAY
  return findFormula(catalog, choices.formula).arrivals?.[0] === FRIDAY
}

export const startsAt = (catalog: Catalog, choices: StayChoices): string =>
  fridayArrival(catalog, choices) ? '16:00' : findFormula(catalog, choices.formula).starts

// Tout est à libérer à 17h, à 18h le dimanche.
export function endsAt(catalog: Catalog, choices: StayChoices): string {
  const nights = nightsOf(catalog, choices)
  if (nights === 0) return choices.evenings ? '23:00' : '18:00'
  if (!choices.arrival) return choices.formula === 'weekend' ? '18:00' : '17:00'
  return weekday(addDays(choices.arrival, nights)) === 0 ? '18:00' : '17:00'
}

export function initialChoices(catalog: Catalog): StayChoices {
  return settle(
    {
      type: '', name: '', formula: 'weekend', nights: 3, mode: 'exact', arrival: null, margin: 0, months: [], moment: 'semaine',
      people: 15, leaders: 1, children: 0, childrenAges: '', sleepers: 15, campers: 0,
      lodgingId: null, tiny: false, linen: false, linenSingle: 0, linenDouble: 0,
      hall: catalog.halls[0].id, evenings: false, setups: [], kitchen: false, catering: '',
      donkeys: false, donkeysDay: 1, tour: false, disc: false, discPeople: 15,
    },
    catalog,
  )
}

const between = (value: number, min: number, max: number) => Math.min(max, Math.max(min, value))

const stayDays = (arrival: string, nights: number) => Array.from({ length: nights + 1 }, (_, day) => addDays(arrival, day))

function free(busy: string[], arrival: string | null, nights: number): boolean {
  return !arrival || stayDays(arrival, nights).every((day) => !busy.includes(day))
}

export const hallFits = (hall: Hall, people: number) => people <= hall.max
export const hallFree = (catalog: Catalog, hall: Hall, choices: StayChoices, arrival = choices.arrival) =>
  free(hall.busy, arrival, nightsOf(catalog, choices))

// Tranches de Vie cuisine le vendredi en journée : un groupe qui arrive ce
// jour-là prend la cuisine dès 18h.
export const kitchenFromEvening = (catalog: Catalog, choices: StayChoices): boolean =>
  nightsOf(catalog, choices) > 0 && choices.arrival !== null && catalog.kitchen.fridayEvenings.includes(choices.arrival)
export function kitchenFree(catalog: Catalog, choices: StayChoices): boolean {
  const busy = kitchenFromEvening(catalog, choices) ? catalog.kitchen.busy.filter((day) => day !== choices.arrival) : catalog.kitchen.busy
  return free(busy, choices.arrival, nightsOf(catalog, choices))
}

function openHalls(catalog: Catalog, choices: StayChoices, arrival: string | null): Hall[] {
  return catalog.halls.filter((hall) => hallFits(hall, choices.people) && hallFree(catalog, hall, choices, arrival))
}

// La tiny house accueille l'animation, deux personnes au plus : le gîte n'a plus
// qu'à loger les autres.
export const tinyFree = (catalog: Catalog, choices: StayChoices, arrival = choices.arrival): boolean =>
  catalog.tiny !== null && (!arrival || placeFree(catalog.tiny, arrival, nightsOf(catalog, choices)))
export function tinyGuests(catalog: Catalog, choices: StayChoices): number {
  return choices.tiny && catalog.tiny ? Math.min(between(choices.leaders, 1, catalog.tiny.beds), choices.sleepers) : 0
}
export const lodgingGuests = (catalog: Catalog, choices: StayChoices): number => choices.sleepers - tinyGuests(catalog, choices)

function openLodgings(catalog: Catalog, choices: StayChoices, arrival: string | null): Lodging[] {
  const nights = nightsOf(catalog, choices)
  const guests = tinyFree(catalog, choices, arrival) ? lodgingGuests(catalog, choices) : choices.sleepers
  return catalog.lodgings.filter((lodging) => fits(lodging, guests) && (!arrival || placeFree(lodging, arrival, nights)))
}

// Les tentes, d'avril à octobre : toutes les nuits du séjour.
export function campingOpen(catalog: Catalog, arrival: string | null, nights: number): boolean {
  if (!arrival) return true
  return stayDays(arrival, nights).slice(0, -1).every((night) => catalog.campingMonths.includes(Number(night.slice(5, 7))))
}

// Vendredi et samedi se louent ensemble.
function wholeWeekends(arrival: string, nights: number): boolean {
  const last = addDays(arrival, nights - 1)
  return weekday(arrival) !== SATURDAY && weekday(last) !== FRIDAY
}

// « La totale » : Le Grand-Duc, les 2 salles et la cuisine pro, 2 nuits au moins.
export function fullPackage(catalog: Catalog, choices: StayChoices): boolean {
  const lodging = catalog.lodgings.find((candidate) => candidate.id === choices.lodgingId)
  return lodging?.name === catalog.fullPackageLodging && choices.hall === 'deux_salles' && nightsOf(catalog, choices) >= 2 && kitchenFree(catalog, choices)
}

// Un jour d'ARRIVÉE : libre, complet (barré) ou hors règle.
export function dayState(catalog: Catalog, choices: StayChoices, day: string): DayState {
  const { arrivals } = findFormula(catalog, choices.formula)
  const nights = nightsOf(catalog, choices)
  if (day < catalog.firstDay || day > catalog.lastDay) return 'off'
  if (arrivals && !arrivals.includes(weekday(day))) return 'off'
  if (nights > 0 && !wholeWeekends(day, nights)) return 'off'
  if (choices.campers > 0 && !campingOpen(catalog, day, nights)) return 'off'
  if (nights > 0 && openLodgings(catalog, choices, day).length === 0) return 'full'
  return openHalls(catalog, choices, day).length > 0 ? 'free' : 'full'
}

// Après chaque changement, remet les choix d'accord entre eux : rien
// d'impossible ne reste coché.
export function settle(choices: StayChoices, catalog: Catalog): StayChoices {
  const formula = findFormula(catalog, choices.formula)
  const next = { ...choices, nights: between(choices.nights, 1, catalog.maxNights) }
  const nights = formula.nights ?? next.nights
  next.people = between(next.people, formula.min, formula.max)
  next.leaders = between(next.leaders, 0, next.people)
  next.children = between(next.children, 0, next.people)
  next.sleepers = between(next.sleepers, 1, Math.min(next.people, catalog.maxBeds))
  next.campers = nights === 0 ? 0 : between(next.campers, 0, Math.min(next.people - next.sleepers, catalog.maxCampers))
  if (next.mode === 'flexible') next.arrival = null
  if (next.arrival && dayState(catalog, next, next.arrival) !== 'free') next.arrival = null

  if (nights === 0 || !tinyFree(catalog, next)) next.tiny = false
  if (nights > 0) {
    const open = openLodgings(catalog, next, next.arrival)
    if (!open.some((lodging) => lodging.id === next.lodgingId)) next.lodgingId = open[0]?.id ?? null
  } else {
    next.lodgingId = null
    next.linen = false
  }
  next.linenSingle = between(next.linenSingle, 0, next.sleepers)
  next.linenDouble = between(next.linenDouble, 0, next.sleepers)

  const halls = openHalls(catalog, next, next.arrival)
  if (!halls.some((hall) => hall.id === next.hall)) next.hall = halls[0]?.id ?? next.hall
  if (!kitchenFree(catalog, next)) next.kitchen = false
  next.donkeysDay = nights === 0 ? 0 : between(next.donkeysDay, 1, nights)
  next.discPeople = between(next.discPeople, 1, Math.min(next.people, catalog.experiences.disc?.max ?? next.people))
  return next
}

// Changer le groupe emmène avec lui les nombres qui le suivaient ; le gîte et la
// salle proposés suivent aussi, un autre choix est gardé.
export function change(choices: StayChoices, patch: Partial<StayChoices>, catalog: Catalog): StayChoices {
  const next = { ...choices, ...patch }
  // Cocher la tiny house ne change pas de gîte tout seul.
  if (patch.lodgingId === undefined && patch.tiny === undefined && choices.lodgingId === openLodgings(catalog, choices, choices.arrival)[0]?.id) next.lodgingId = null
  if (patch.hall === undefined && choices.hall === openHalls(catalog, choices, choices.arrival)[0]?.id) next.hall = ''
  if (patch.linen && choices.linenSingle + choices.linenDouble === 0) next.linenSingle = choices.sleepers
  // Cuisiner soi-même, c'est louer la cuisine pro ; elle reste décochable.
  if (patch.catering === 'autonomie' || patch.catering === 'mixte') next.kitchen = true

  const { people } = settle(next, catalog)
  if (people !== choices.people) {
    if (choices.sleepers === Math.min(choices.people, catalog.maxBeds) && patch.sleepers === undefined) next.sleepers = Math.min(people, catalog.maxBeds)
    if (choices.discPeople === Math.min(choices.people, catalog.experiences.disc?.max ?? choices.people)) next.discPeople = people
  }
  if (next.sleepers !== choices.sleepers && choices.linenSingle === choices.sleepers && patch.linenSingle === undefined) next.linenSingle = next.sleepers
  return settle(next, catalog)
}

export const datesReady = (choices: StayChoices) => (choices.mode === 'flexible' ? choices.months.length > 0 : choices.arrival !== null)

// L'étape 1 est complète : un type de stage, et une date ou au moins un mois.
export const stayReady = (choices: StayChoices) => choices.type !== '' && datesReady(choices)
