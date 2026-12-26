import type { AvatarPerson, BadgeTone, StatusKind } from '../ui'

export type Category = { value: string; label: string; tone: BadgeTone }

export type Cycle = {
  id: number
  name: string
  url: string
  status: { kind: StatusKind; label: string }
  dates: string
  duration: string
  // Rien une fois le cycle clos.
  closingUrl: string | null
}

export type ActionRow = {
  id: number
  label: string
  category: Category
  completed: boolean
  // Le total engagé : `unitHours` × `occurrences`.
  hours: number
  unitHours: number | null
  occurrences: number
  completedOccurrences: number
  deferralCount: number
}

export type LiveAction = ActionRow & {
  url: string
  actualHours: number
  economic: boolean
  team: string | null
  teamId: string
  copiedTo: string | null
}

export type Target = { id: number; label: string; achieved: boolean; url: string }

export type ReportHours = { planned: number; done: number; deferred: number; dropped: number; pending: number }

export type LoadState = 'ok' | 'tight' | 'overload' | 'idle'

export type { AvatarPerson }
