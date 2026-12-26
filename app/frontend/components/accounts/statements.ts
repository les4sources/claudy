import type { StatusKind } from '../ui'

// Un décompte émis, tel que `AccountStatements::PageProps` le rend.
export type Statement = {
  id: number
  account: string
  code: string
  accountUrl: string
  status: { kind: StatusKind; label: string }
  reminders: number
  openingCents: number
  movesCents: number
  closingCents: number
  // Le solde du grand livre, quand il ne dit plus la même chose.
  ledgerCents: number | null
  sent: boolean
  settled: boolean
  regenerable: boolean
  urls: { public: string; send: string; remind: string; regenerate: string; settle: string; cancel: string }
}
