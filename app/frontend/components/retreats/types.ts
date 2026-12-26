// Ce que Rails envoie au formulaire des mises au vert (`Retreats::FormProps`)
// et ce que la page lui rend (`Retreats::Selection`).

export type Formula = {
  id: string
  title: string
  group: string
  detail: string
  hours: string
  nights: number
  starts: string
  ends: string
  min: number
  max: number
  capacity: string
}

// `busy` : nuits réservées ; `closed` : jours d'indisponibilité, départ compris.
export type Place = { id: number; name: string; busy: string[]; closed: string[] }
export type Lodging = Place & { beds: number; detail: string }
export type Tiny = Place & { nightCents: number }
export type Hall = { id: string; name: string; detail: string; busy: string[] }
export type ActivityKey = 'donkeys' | 'tour' | 'disc'
export type Activity = { name: string; max: number; fixedCents: number; priceCents: number; minimumCents: number; cautionCents: number | null }
export type Choice = { id: string; label: string }

export type Catalog = {
  formulas: Formula[]
  firstDay: string
  lastDay: string
  lodgings: Lodging[]
  tiny: Tiny | null
  halls: Hall[]
  experiences: Partial<Record<ActivityKey, Activity>>
  moments: Choice[]
  meals: Choice[]
  organizationTypes: string[]
  countries: { value: string; label: string }[]
}

// `jour` couvre aussi la fin d'après-midi : la salle est bloquée la journée.
export type Slot = 'jour' | 'soir'

export type StayChoices = {
  formula: string
  mode: 'exact' | 'flexible'
  arrival: string | null
  margin: number
  months: string[]
  moment: string
  people: number
  sleepers: number
  lodgingId: number | null
  facilitator: boolean
  tiny: boolean
  hall: string
  // Rang du jour (0 = arrivée) → moments de salle.
  donkeys: boolean
  donkeysDay: number
  tour: boolean
  disc: boolean
  discPeople: number
  meals: string[]
}

export type ContactFields = {
  organization: string
  organizationType: string
  firstName: string
  lastName: string
  email: string
  phone: string
  project: string
} & BillingFields

export type BillingFields = {
  invoiceRequested: boolean
  billingName: string
  billingVat: string
  billingNoVat: boolean
  billingAddress: string
  billingZip: string
  billingCity: string
  billingCountry: string
}

export type Estimate = {
  lines: { label: string; amountCents: number }[]
  totalCents: number
  perPersonCents: number
  depositCents: number
  cautionCents: number
}
