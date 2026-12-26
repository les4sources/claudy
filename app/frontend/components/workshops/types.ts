import type { Activity, ActivityKey, BillingFields, Choice, Estimate, Hall as RetreatHall, Lodging, Tiny } from '../retreats/types'

// Ce que Rails envoie au formulaire des stages (`Workshops::FormProps`) et ce
// que la page lui rend (`Workshops::Selection`).

export type Formula = {
  id: string
  title: string
  group: string
  detail: string
  hours: string
  // `null` : la durée se choisit (de 1 à `maxNights` nuits).
  nights: number | null
  // Jours d'arrivée possibles (0 = dimanche) ; `null` = tous.
  arrivals: number[] | null
  starts: string
  min: number
  max: number
  capacity: string
}

export type Hall = RetreatHall & { max: number }

export type Catalog = {
  types: string[]
  formulas: Formula[]
  maxNights: number
  maxBeds: number
  maxCampers: number
  campingMonths: number[]
  firstDay: string
  lastDay: string
  lodgings: Lodging[]
  // La tiny house, pour l'animation : `beds` personnes dans un lit double.
  tiny: (Tiny & { beds: number }) | null
  fullPackageLodging: string
  halls: Hall[]
  // `fridayEvenings` : prise en journée, libre dès 18h pour qui arrive ce vendredi.
  kitchen: { busy: string[]; fridayEvenings: string[] }
  setups: string[]
  catering: Choice[]
  recurring: string[]
  experiences: Partial<Record<ActivityKey, Activity>>
  moments: Choice[]
  organizerTypes: string[]
  prices: { campingCents: number; linenSingleCents: number; linenDoubleCents: number }
  countries: { value: string; label: string }[]
}

export type StayChoices = {
  type: string
  name: string
  formula: string
  nights: number
  mode: 'exact' | 'flexible'
  arrival: string | null
  margin: number
  months: string[]
  moment: string
  people: number
  leaders: number
  children: number
  childrenAges: string
  sleepers: number
  campers: number
  lodgingId: number | null
  tiny: boolean
  linen: boolean
  linenSingle: number
  linenDouble: number
  hall: string
  evenings: boolean
  setups: string[]
  kitchen: boolean
  catering: string
  donkeys: boolean
  donkeysDay: number
  tour: boolean
  disc: boolean
  discPeople: number
}

export type ContactFields = {
  organization: string
  organizerType: string
  firstName: string
  lastName: string
  email: string
  phone: string
  project: string
  recurring: string
  shuttle: boolean
} & BillingFields

// `fullPackage` : « La totale », quand elle coûte moins que ce qui est choisi.
export type WorkshopEstimate = Estimate & { fullPackage: { totalCents: number; savingCents: number } | null }
