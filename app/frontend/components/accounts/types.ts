import type { SelectOption, StatusKind } from '../ui'

// Les comptes courants, tels que `MemberAccounts::PageProps` (Ruby) les envoie.
// Un montant positif est dû par le compte, un montant négatif est en sa faveur.

export type Account = {
  id: number
  name: string
  code: string
  kind: 'household' | 'human' | 'entity'
  // « Ménage · Famille Dupont », « Personne », « Entité ».
  anchor: string
  active: boolean
  balanceCents: number
  url: string
}

export type MonthState = 'regle' | 'partiel' | 'en_attente' | 'en_cours' | 'avance' | 'rien' | 'a_venir'

export type StripCell = {
  state: MonthState
  shape: StatusKind
  label: string
  month: string
  amountCents: number | null
  remainingCents: number | null
  // La part déjà réglée du mois, en pour cent.
  settledShare: number | null
  url: string | null
}

export type Strip = {
  year: number
  previous: { year: number; url: string } | null
  next: { year: number; url: string } | null
  months: { label: string; current: boolean }[]
  rows: { flow: string; label: string; cells: StripCell[] }[]
  legend: { state: MonthState; shape: StatusKind; label: string }[]
}

export type Outstanding = {
  totalCents: number
  since: string | null
  advanceCents: number
  postes: { flow: string; label: string; count: number; amountCents: number; url: string }[]
  advances: { label: string; amountCents: number }[]
}

// Ce qui a été versé et que rien n'a encore consommé, poste par poste.
export type Credit = {
  label: string
  amountCents: number
  // `amountCents` : ce qu'il reste du versement ; `paidCents` : ce qu'il valait.
  lines: { key: string; date: string; label: string; communication: string | null; amountCents: number; paidCents: number }[]
}

export type LedgerEntry = {
  id: number
  date: string
  label: string
  detail: string | null
  amountCents: number
  locked: boolean
  url: string
}

export type LedgerGroup = {
  key: string
  period: string
  label: string
  channel: string
  communication: string | null
  amountCents: number
  entries: LedgerEntry[]
}

type DetailLine = { key: string; date: string; label: string; detail: string | null; amountCents: number }

export type AccountDetail =
  | {
      kind: 'poste'
      title: string
      since: string | null
      count: number
      totalCents: number
      months: { label: string; totalCents: number; lines: DetailLine[] }[]
    }
  | {
      kind: 'month'
      title: string
      status: { shape: StatusKind; label: string }
      billedCents: number
      settledCents: number
      remainingCents: number
      lines: (DetailLine & { remainingCents: number })[]
    }

export type EntryChoices = { flows: SelectOption[]; methods: SelectOption[]; channels: SelectOption[] }
