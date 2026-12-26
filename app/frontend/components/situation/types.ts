import type { StatusKind } from '../ui'
import type { BalanceLineProps } from '../finance/BalanceLine'

// Les listes qui s'ouvrent derrière un montant (`Situation::VerdictDetail`).
export type DetailPart = 'incoming' | 'outgoing' | 'liabilities_later' | 'loans'

export type Figure = {
  key: string
  label: string
  // Vide quand Claudy ne sait pas : la note dit pourquoi.
  value: string | null
  notes: string[]
  url: string | null
  detail: DetailPart | null
  negative: boolean
  muted: boolean
  stale: boolean
}

export type StatusProps = { kind: StatusKind; label: string }

export type Deadline = {
  id: number
  title: string
  date: string
  late: boolean
  status: StatusProps | null
  amount: string | null
  url: string | null
}

export type Health = {
  id: number
  name: string
  form: string
  short: string
  status: StatusProps
  // Avant, le montant qui répond (surligné), après.
  phrase: [string, string | null, string | null]
  url: string | null
  today: Figure[]
  pending: string | null
  calculation: { rows: { label: string; value: string; kind: 'sub' | 'total' | null; detail: DetailPart | null }[]; reserves: string[] } | null
  soon: {
    chart: BalanceLineProps | null
    figures: Figure[]
    treasuryUrl: string | null
    deadlines: Deadline[]
    more: number
    deadlinesUrl: string | null
  }
  later: Figure[]
  owed: { key: string; label: string; sub: string; amount: string; url: string | null }[]
}

export type Signal = { level: 'no' | 'warn' | 'info'; status: StatusProps; entity: string | null; text: string; url: string | null }

export type VerdictDetail = {
  part: DetailPart
  over: string
  title: string
  intro: string
  whenLabel: string
  totalCents: number
  groups: {
    label: string
    totalCents: number
    url: string | null
    warning: string | null
    rows: {
      key: string
      label: string
      amountCents: number
      url: string | null
      stay: boolean
      badge: string | null
      sub: string | null
      when: string | null
    }[]
  }[]
  link: { label: string; url: string } | null
}
