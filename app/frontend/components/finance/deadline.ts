import type { StatusKind } from '../ui'

// Une échéance comptable, telle que la pose `Bookkeeping::DeadlineProps#row`.
// Une échéance de paiement n'a pas de `doneUrl` : elle se solde par sa facture.
export type DeadlineRow = {
  id: number
  title: string
  entity: string
  date: string
  late: boolean
  open: boolean
  timing: string | null
  payment: string | null
  status: { kind: StatusKind; label: string }
  url: string
  encodeUrl: string | null
  startUrl: string | null
  doneUrl: string | null
}
