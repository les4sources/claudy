// Ce que la page d'un pôle reçoit (`Teams::PageProps`, `Teams::AccountsProps`).
import type { Due } from '../projects/types'
import type { AvatarPerson, StatusKind } from '../ui'

export type Linked = { name: string; url: string }
export type Totals = { revenueCents: number; expenseCents: number }

export type Accounts = {
  year: number
  currentYear: boolean
  elapsedPercent: number
  subTeams: string[]
  gaps: { pendingCount: number; unassigned: Totals | null } | null
  health: Totals & {
    kind: StatusKind
    label: string
    netCents: number
    upcomingCents: number
    projectedNetCents: number
    previous: (Totals & { netCents: number }) | null
  }
  budget: (Totals & { netCents: number; expectedNetCents: number; notes: string | null; detailed: boolean }) | null
  toValidate: { count: number; totalCents: number; invoices: { id: number; name: string; url: string; date: string; totalCents: number; team: string | null }[] }
  inPreparation: { invoicesCents: number; expenseReportsCents: number }
  months: Totals[]
  byTeam: (Totals & { id: number; name: string; url: string | null; netCents: number })[]
  movements: { id: number; date: string; label: string; team: string | null; accountCode: string; accountName: string; amountCents: number }[]
  // Vide quand la Comptabilité n'est pas ouverte à qui regarde.
  urls: {
    previous: string
    current: string
    next: string
    budget: string | null
    budgetDetail: string | null
    unallocated: string | null
    toValidate: string | null
    analyticBalance: string | null
  }
}

type ProjectCounts = Linked & { id: number; doneCount: number; totalCount: number }
export type OngoingProject = ProjectCounts & { paused: boolean; overdueCount: number; carrier: AvatarPerson | null; team: string | null; due: Due }
export type Projects = {
  summary: string
  // Le pôle en regroupe d'autres : leurs projets sont là aussi.
  shared: boolean
  ongoing: OngoingProject[]
  finished: ProjectCounts[]
  upcoming: { id: number; name: string; url: string; project: string; due: Due }[]
}
