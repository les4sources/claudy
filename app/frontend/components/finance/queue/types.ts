import type { SelectOption, StatusKind } from '../../ui'

// Une ligne de trésorerie dans une liste (`Bookkeeping::CashEntryProps#row`).
export type EntryRow = {
  id: number
  date: string
  longDate: string
  title: string | null
  party: string
  source: { kind: 'bank' | 'cash' | 'stripe'; triodos: boolean; title: string }
  amountCents: number
  remainingCents: number
  started: boolean
  status: { kind: StatusKind; label: string }
  comments: { count: number; url: string } | null
  // `null` : sa fiche est fermée à qui lit.
  url: string | null
}

export type Allocation = { id: number; account: string; team: string | null; entity: string; amountCents: number }

export type EntryDetail = {
  heading: string
  account: string
  counterparty: string | null
  iban: string | null
  valueDate: string | null
  transactionCode: string | null
  statementRef: string | null
  communication: string | null
  label: string | null
  allocations: Allocation[]
}

export type DetailedRow = EntryRow & { detail: EntryDetail }

export type Day<T> = { date: string; day: number; month: string; weekday: string; year: number | null; title: string; lines: T[] }

export type Suggestion = {
  id: number
  account: string
  team: string | null
  amountCents: number
  rationale: string
  source: string
  confidence: number
  // Vers le compte artisanat : l'artisan que dit la communication ('' = aucun).
  consignorId: string | null
  url: string
}

// Une piste de rapprochement (`Bookkeeping::QueueLeads`). Elle n'a rien écrit :
// c'est son bouton qui affecte.
export type Lead = {
  key: string
  title: string
  text: string | null
  reason: string | null
  see: { label: string; url: string } | null
  action: { label: string; url: string } | null
  lines: { label: string; amountCents: number; team: string | null }[]
  settle: { flow: string; amountCents: number } | null
  note: string | null
}

export type StayChoices = {
  options: (SelectOption & { amountCents: number })[]
  proposedId: string
  remainingCents: number
  url: string
}

export type AllocationChoices = {
  accounts: SelectOption[]
  teams: SelectOption[]
  entities: SelectOption[]
  events: SelectOption[]
  consignors: SelectOption[]
  craftAccountId: string | null
}

export type AllocationLine = { entityId: string; craft: boolean; consignorId: string; allocateUrl: string }

export type QueueLine = DetailedRow & {
  hint: string | null
  leads: Lead[]
  suggestion: Suggestion | null
  suggestionUrl: string | null
  staysUrl: string | null
  form: AllocationLine
}

export type PageOf = { number: number; count: number; total: number; perPage: number; baseUrl: string }
