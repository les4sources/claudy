import { addDays, weekday } from './dates'
import type { Catalog, ContactFields, Formula, Lodging, Place, Slot, StayChoices } from './types'

// Les règles du formulaire côté page. Le serveur les revérifie toutes
// (`Retreats::Selection`) : ici elles servent à ne rien proposer d'impossible.

export const EMPTY_CONTACT: ContactFields = {
  organization: '', organizationType: '', firstName: '', lastName: '', email: '', phone: '', project: '',
  invoiceRequested: false, billingName: '', billingVat: '', billingNoVat: false,
  billingAddress: '', billingZip: '', billingCity: '', billingCountry: 'BE',
}

export const findFormula = (catalog: Catalog, id: string): Formula =>
  catalog.formulas.find((formula) => formula.id === id) ?? catalog.formulas[0]

// La salle est louée d'office du début à la fin du séjour (Michael, 2026-12-22).
export function hallSlots(formula: Formula): Record<string, Slot[]> {
  if (formula.nights === 0) return { 0: ['jour'] }
  const slots: Record<string, Slot[]> = {}
  for (let day = 0; day <= formula.nights; day++) slots[day] = day === formula.nights ? ['jour'] : ['jour', 'soir']
  return slots
}

export function initialChoices(catalog: Catalog): StayChoices {
  const formula = findFormula(catalog, 'r24')
  return settle(
    {
      formula: formula.id, mode: 'exact', arrival: null, margin: 0, months: [], moment: 'semaine',
      people: 12, sleepers: 12, lodgingId: null, facilitator: false, tiny: false,
      hall: catalog.halls[0].id,
      donkeys: false, donkeysDay: 1, tour: false, disc: false, discPeople: 12, meals: [],
    },
    catalog,
  )
}

const between = (value: number, min: number, max: number) => Math.min(max, Math.max(min, value))

export function placeFree(place: Place, arrival: string, nights: number): boolean {
  for (let i = 0; i < nights; i++) if (place.busy.includes(addDays(arrival, i))) return false
  for (let i = 0; i <= nights; i++) if (place.closed.includes(addDays(arrival, i))) return false
  return true
}

export function hallFree(catalog: Catalog, hallId: string, choices: StayChoices, arrival = choices.arrival): boolean {
  const hall = catalog.halls.find((candidate) => candidate.id === hallId)
  if (!hall || !arrival) return true
  const { nights } = findFormula(catalog, choices.formula)
  return Array.from({ length: nights + 1 }, (_, day) => addDays(arrival, day)).every((day) => !hall.busy.includes(day))
}

export const fits = (lodging: Lodging, sleepers: number) => lodging.beds >= sleepers

function openLodgings(catalog: Catalog, choices: StayChoices, arrival: string | null): Lodging[] {
  const { nights } = findFormula(catalog, choices.formula)
  return catalog.lodgings.filter((lodging) => fits(lodging, choices.sleepers) && (!arrival || placeFree(lodging, arrival, nights)))
}

// Le gîte proposé : le plus petit qui convient et qui est libre.
export const proposedLodging = (catalog: Catalog, choices: StayChoices): Lodging | undefined =>
  openLodgings(catalog, choices, choices.arrival)[0]

export type DayState = 'free' | 'full' | 'off'

// Un jour d'ARRIVÉE : libre, complet (barré) ou hors règle (avec nuit, du lundi
// au jeudi, départ compris).
export function dayState(catalog: Catalog, choices: StayChoices, day: string): DayState {
  const { nights } = findFormula(catalog, choices.formula)
  if (day < catalog.firstDay || day > catalog.lastDay) return 'off'
  if (nights > 0 && (weekday(day) < 1 || weekday(day) + nights > 4)) return 'off'
  if (nights > 0 && openLodgings(catalog, choices, day).length === 0) return 'full'
  return catalog.halls.some((hall) => hallFree(catalog, hall.id, choices, day)) ? 'free' : 'full'
}

// Après chaque changement, remet les choix d'accord entre eux : le groupe dans
// les bornes de la formule, une date encore libre, un gîte et une salle qui
// conviennent. Rien d'impossible ne reste coché.
export function settle(choices: StayChoices, catalog: Catalog): StayChoices {
  const formula = findFormula(catalog, choices.formula)
  const next = { ...choices }
  next.people = between(next.people, formula.min, formula.max)
  next.sleepers = between(next.sleepers, 1, next.people)
  if (next.mode === 'flexible') next.arrival = null
  if (next.arrival && dayState(catalog, next, next.arrival) !== 'free') next.arrival = null

  if (formula.nights > 0) {
    const open = openLodgings(catalog, next, next.arrival)
    if (!open.some((lodging) => lodging.id === next.lodgingId)) next.lodgingId = open[0]?.id ?? null
  } else {
    next.lodgingId = null
    next.facilitator = false
  }
  const tinyOpen = catalog.tiny && (!next.arrival || placeFree(catalog.tiny, next.arrival, formula.nights))
  if (!next.facilitator || !tinyOpen) next.tiny = false

  if (!hallFree(catalog, next.hall, next)) {
    next.hall = catalog.halls.find((hall) => hallFree(catalog, hall.id, next))?.id ?? next.hall
  }
  next.donkeysDay = formula.nights === 0 ? 0 : between(next.donkeysDay, 1, formula.nights)
  next.discPeople = between(next.discPeople, 1, catalog.experiences.disc?.max ?? formula.max)
  return next
}

// Changer le groupe emmène avec lui les nombres qui le suivaient.
export function change(choices: StayChoices, patch: Partial<StayChoices>, catalog: Catalog): StayChoices {
  const next = { ...choices, ...patch }
  // Le gîte proposé suit le groupe et les dates ; un autre choix est gardé.
  if (patch.lodgingId === undefined && choices.lodgingId === proposedLodging(catalog, choices)?.id) next.lodgingId = null
  const people = settle(next, catalog).people
  if (people !== choices.people) {
    if (choices.sleepers === choices.people && patch.sleepers === undefined) next.sleepers = people
    if (choices.discPeople === choices.people) next.discPeople = people
  }
  return settle(next, catalog)
}

// L'étape 1 est complète : une date, ou au moins un mois.
export const datesReady = (choices: StayChoices) =>
  choices.mode === 'flexible' ? choices.months.length > 0 : choices.arrival !== null
