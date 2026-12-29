// Ce que Rails envoie à la page Cuisine et à ses formulaires
// (`Kitchen::BoardProps`, `Kitchen::StayChoice`, `Kitchen::OrderFormProps`).
import type { AvatarPerson, Segment, SelectOption, StatusKind } from '../ui'

export type Gesture = 'take' | 'accept' | 'accept_mine' | 'refuse' | 'firm' | 'confirm' | 'assign' | 'cancel'

export type Order = {
  id: number
  date: { main: string; sub: string | null }
  moment: string | null
  client: string
  stay: { id: number; url: string } | null
  origin: string
  label: string
  trio: boolean
  warnings: string[]
  notes: string | null
  people: number | null
  responsible: AvatarPerson | null
  requestedAt: string
  stale: boolean
  clientStatus: { kind: StatusKind; label: string }
  reason: string | null
  priceCents: number | null
  waitingFor: string | null
  explanation: string | null
  muted: boolean
  gestures: Gesture[]
  menu: {
    attach: boolean
    statuses: { value: string; label: string }[]
    cancel: boolean
    assign: string | null
    withdraw: boolean
    shopping: boolean
    deleteText: string
  }
  urls: {
    edit: string
    refusal: string
    status: string
    assign: string
    accept: string
    attach: string
    shopping: string
    destroy: string
  }
}

export type ColumnKey =
  | 'date' | 'moment' | 'client' | 'kind' | 'people' | 'responsible' | 'requested_at'
  | 'client_status' | 'reason' | 'price' | 'waiting_for' | 'actions'

export type Section = {
  status: string
  pill: { kind: StatusKind; label: string } | null
  title: string
  hint: string | null
  layout: 'table' | 'cards'
  columns: { key: ColumnKey; title: string }[]
  groups: { key: string; title: string | null; detail: string | null; orders: Order[] }[]
}

export type Person = AvatarPerson & { id: number }

export type BoardData = {
  today: string
  view: 'kitchen' | 'reception' | 'past' | 'out'
  phrase: string
  waiting: string[] | null
  views: (Omit<Segment, 'count'> & { count: number | null })[]
  filters: { label: string; items: { label: string; href: string; current: boolean; count: number | null }[] } | null
  sections: Section[]
  totalCents: number | null
  archives: { label: string; href: string; current: boolean; count: number }[]
  oldArchivesUrl: string | null
  people: Person[]
  urls: { board: string; newOrder: string; reporting: string; staySearch: string }
}

export type Day = { date: string; weekday: string; short: string; label: string; edge: string | null }
export type StayChoice = { id: number; label: string; group: string | null; contact: string; days: Day[] }

export type Kind = SelectOption & { value: string; rateCents: number | null }
export type HistoryEntry = { at: string; author: string; created: boolean; changes: { label: string; before: string; after: string }[] }

export type OrderFormData = {
  order: {
    kind: string
    moment: string
    date: string
    people: string
    unitPriceCents: number | null
    responsibleHumanId: string
    notes: string
    status: string
    cancellationReason: string
  } | null
  stay: (StayChoice & { url: string }) | null
  contactLabel: string
  origin: string
  history: HistoryEntry[]
  options: { kinds: Kind[]; moments: SelectOption[]; origins: SelectOption[]; statuses: SelectOption[]; people: SelectOption[] }
  // Ce qu'on doit à qui a cuisiné, pour qui peut le voir.
  cook: { person: string; feeCents: number; how: string; state: string; statementUrl: string | null } | null
  gouterCents: number | null
  trioCents: number | null
  deleteText: string | null
  urls: { submit: string; board: string; staySearch: string }
}
