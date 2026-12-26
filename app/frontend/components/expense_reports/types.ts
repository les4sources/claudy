import type { StatusKind } from '../ui'

export type ReportSummary = {
  id: number
  title: string
  details: string
  hint: string
  status: { kind: StatusKind; label: string }
  totalCents: number
  url: string
  editUrl: string | null
}
