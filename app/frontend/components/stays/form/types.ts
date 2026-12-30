import type { EditorUrls, StatusKind } from '../../ui'
import type { ActivityStatus } from '../types'

export type Choice = { value: string; label: string }
export type Customer = { id: number; name: string; email: string | null; phone: string | null }
export type NewCustomer = { firstName: string; lastName: string; email: string; phone: string; organization: boolean; organizationName: string }

export type Hall = { kind: string; date: string; period: string }
export type Meal = { id: string; kind: string; moment: string; date: string; people: string; notes: string }
export type Terrace = { date: string; people: string }
// `availabilityId` : déjà enregistrée, avec son nom. `settled` : et confirmée.
export type Activity = {
  availabilityId: string
  experienceId: string
  date: string
  startsAt: string
  participants: string
  status: ActivityStatus
  name: string | null
  settled: boolean
}

// L'ordre de `nights`, une ligne par sorte (`Stays::FormProps::PER_NIGHT`).
export const PER_NIGHT = ['tente', 'van', 'hamac_simple', 'hamac_double'] as const
// L'ordre de `spaces`, une ligne par espace (`Stays::FormProps::SPACES`).
export const SPACES = ['grande_salle', 'petite_salle', 'cuisine_pro'] as const

export type Initial = {
  customer: Customer | null
  arrivalDate: string
  departureDate: string
  arrivalTime: string
  departureTime: string
  adults: string
  children: string
  dogsCount: string
  groupName: string
  category: string
  roomsMode: boolean
  lodgingId: string
  roomIds: number[]
  // Une valeur par nuit ou par jour, comptée depuis l'arrivée : la composition
  // suit quand le séjour se décale.
  lodgingNights: string[]
  extraLodging: boolean
  spaces: string[][]
  halls: Hall[]
  spacesNote: string
  nights: string[][]
  linenSingle: string
  linenDouble: string
  linenIncluded: boolean
  activities: Activity[]
  meals: Meal[]
  terraces: Terrace[]
  source: string
  platform: string
  status: string
  internalNotes: string
  publicNotes: string
  priceOverrideCents: number | null
  invoiceStatus: string
}

export type Values = Omit<Initial, 'priceOverrideCents'> & {
  newCustomer: NewCustomer | null
  priceOverride: string
  forceAvailability: boolean
  initialPayment: boolean
  // null : l'acompte du devis, tant qu'on n'a rien tapé.
  initialAmount: string | null
}

// Ce que Rails recalcule à chaque changement (`Stays::FormLive`).
export type Live = {
  arrivalDate: string | null
  departureDate: string | null
  freeNights: Record<string, boolean[]>
  roomsFree: boolean | null
  quote: { totalCents: number; depositCents: number; lines: { label: string; amountCents: number }[] } | null
}

export type Options = {
  lodgings: { value: string; label: string; hint: string | null; rooms: { value: number; label: string }[] }[]
  extra: { id: number; name: string; nightCents: number } | null
  spaces: (Choice & { hint: string })[]
  experiences: Choice[]
  mealKinds: Choice[]
  mealMoments: Choice[]
  categories: Choice[]
  statuses: Choice[]
  invoices: Choice[]
}

export type Rates = Record<'tente' | 'van' | 'hamacSimple' | 'hamacDouble' | 'linenSingle' | 'linenDouble' | 'terrace', number | null>

export type StayFormProps = {
  initial: Initial
  live: Live
  options: Options
  rates: Rates
  editor: EditorUrls
  returnTo: string | null
  urls: { submit: string; quote: string; customers: string; index: string; back: string }
  // À la modification.
  stay?: {
    id: number
    name: string
    url: string
    status: { kind: StatusKind; label: string }
    canceled: boolean
    origin: { catchAll: boolean; contacts: string[] } | null
    duplicateUrl: string
  }
  // À la création, en partant d'un autre séjour.
  copy?: { id: number; name: string | null; period: string | null; dated: boolean; url: string } | null
}

export type Errors = Record<string, string | undefined>
// Ce que reçoit chaque section du formulaire.
export type Part = { values: Values; set: (change: Partial<Values>) => void; errors: Errors; options: Options }
