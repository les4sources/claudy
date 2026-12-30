// Ce que rend `Stays::SheetProps` (app/presenters/stays/sheet_props.rb).
import type { AvatarPerson, BadgeTone, IconName, Platform, SelectOption, StatusKind } from '../ui'

export type StatusOf = { kind: StatusKind; label: string }
export type LinkOf = { label: string; url: string }
export type Person = { id: number; name: string }

export type Payment = {
  id: string
  method: string | null
  status: StatusOf | null
  pending: boolean
  refunded: boolean
  date: string
  dateTitle: string | null
  amount: string
  edit: { url: string; amountCents: number; paidOn: string | null; method: string; methods: SelectOption[]; deletable: boolean } | null
  source: { text?: string; link?: LinkOf | null; external?: boolean; cancel?: { url: string; code: string } } | null
}

export type Money = {
  total: string
  waiting: string | null
  progress: number | null
  due: string | null
  payments: Payment[]
  methods: SelectOption[]
  defaultMethod: string
  url: string
  voucher: { max: string; url: string } | null
}

export type Wish = {
  id: number
  name: string
  carriers: string | null
  price: string | null
  notes: string | null
  date: string | null
  startsAt: string | null
  participants: number | null
  performers: Person[] | null
  placeUrl: string
  url: string
}

export type ActivityBooking = {
  id: number
  name: string
  when: string
  carrier: AvatarPerson | null
  adjusted: string | null
  standard: string | null
  missing: string | null
  status: StatusOf
  participants: number
  slot: { date: string; startsAt: string } | null
  duration: string | null
  performers: Person[] | null
  performer: string | null
  performerRequired: boolean
  confirm: { url: string; title: string } | null
  url: string
}

export type ActivityStatus = 'pending' | 'confirmed'
export const ACTIVITY_STATUSES: { value: ActivityStatus; label: string }[] = [
  { value: 'pending', label: 'À confirmer' },
  { value: 'confirmed', label: 'Confirmée' },
]

export type Activities = {
  toConfirm: number
  outcomesUrl: string
  wishes: Wish[]
  wishNote: string
  wishUrl: string
  // `performers` : une activité portée à plusieurs, il faut dire qui l'anime.
  catalogue: { value: string; label: string; performers: Person[] | null }[]
  defaultDate: string | null
  defaultPeople: number | null
  tellsCustomer: boolean
  bookings: ActivityBooking[]
  removed: { id: number; name: string; date: string | null; restoreUrl: string }[]
  url: string
}

export type Kitchen = {
  newUrl: string
  url: string
  uncovered: { id: number; label: string; reason: string | null }[]
  orders: {
    id: number
    label: string
    date: string
    responsible: string | null
    notes: string | null
    reason: string | null
    trio: boolean
    statuses: StatusOf[]
    shoppingUrl: string | null
  }[]
}

export type Services = {
  total: string | null
  lines: { id: number; label: string; amount: string; url: string }[]
  catalogue: (SelectOption & { name: string; amountCents: number | null })[]
  url: string
}

export type Caution = {
  id: number
  label: string
  amount: string
  notes: string | null
  status: StatusOf
  received: boolean
  held: boolean
  url: string
}

export type Party = {
  id: number
  label: string
  number: string | null
  amount: string
  status: StatusOf
  active: boolean
  paidWithStay: boolean
  adminUrl: string | null
  url: string
}

export type PartyCandidate = {
  externalId: string | number
  title: string
  customer: string | null
  paid: boolean
  amount: string
  attached: string | null
}

export type Note = { html: string | null; url: string; edited: string | null }

export type PendingChange = {
  currentTotal: string
  newTotal: string
  delta: string
  refund: { iban: string | null; notice: string } | null
  current: { label: string; amount: string | null }[]
  proposed: { label: string; amount: string | null }[]
  approveUrl: string
  refuseUrl: string
}

export type Billing = {
  transfer: string | null
  status: { value: string; options: SelectOption[]; url: string }
  note: Note
  reassign: { url: string; searchUrl: string; firstName: string | null; lastName: string | null; phone: string | null; group: string | null }
}

export type Sheet = {
  id: number
  over: string
  title: string
  platform: Platform | null
  when: string
  canceled: boolean
  step: number
  deposit: string
  deadline: StatusOf | null
  tags: { tone: BadgeTone; label: string; title?: string }[]
  facts: { arrival: string | null; departure: string | null; people: string | null; customer: string; customerUrl: string; visit: string | null }
  contact: { phone: string | null; email: string | null; noEmail: boolean; pageUrl: string | null }
  pendingChange: PendingChange | null
  money: Money
  composition: { icon: IconName; title: string; detail: string; amount: string | null; status: StatusOf | null }[]
  activities: Activities
  timeline: { title: string; detail: string | null; note: string | null }[]
  kitchen: Kitchen
  services: Services
  cautions: { url: string; items: Caution[] }
  parties: { configured: boolean; url: string; syncUrl: string | null; items: Party[] }
  bar: { total: string | null; lines: { id: number; label: string; amount: string }[]; photos: number; url: string }
  notes: { internal: Note; public: Note }
  billing: Billing
  reporting: { value: string; options: SelectOption[]; url: string }
  actions: {
    status: string
    hint: string
    editUrl: string
    duplicateUrl: string
    statusUrl: string
    preConfirmUrl: string | null
    refuseUrl: string | null
    email: LinkOf | null
    past: { ended: string; email: string; sent: string | null } | null
  }
  editor: { directUploadUrl: string; blobUrlTemplate: string }
}
