// Les props de la page d'un rassemblement, telles que `Gatherings::PageProps`
// (Ruby) les envoie, clés passées en camelCase. Garder les deux alignés.
import type { StatusKind } from '../ui'

export type Person = {
  id: number | null
  name: string
  initials: string
  tone: string
  photoUrl: string | null
}

// Une pièce jointe d'un point : s'ouvre dans un nouvel onglet (PDF, image)
// ou se télécharge.
export type Attachment = { id: number; name: string; size: string; url: string }

export type Point = {
  id: number
  title: string
  done: boolean
  carrier: Person | null
  author: string | null
  descriptionHtml: string | null
  attachments: Attachment[]
  noteHtml: string | null
  earlierNotes: { date: string; html: string }[]
  urls: { update: string; toggle: string; move: string; note: string; newDecision: string }
}

export type AgendaList = {
  key: string
  label: string
  hint: string
  items: Point[]
}

export type GatheringAction = {
  id: number
  label: string
  done: boolean
  assignees: Person[]
  urls: { update: string; toggle: string }
}

export type Decision = {
  id: number
  title: string
  summary: string
  takenAt: string
  recordedBy: string
  agendaItemId: number | null
  agendaItemTitle: string | null
  url: string
}

export type Comment = {
  id: number
  author: Person
  html: string | null
  ago: string
  at: string
  editable: boolean
  url: string
}

export type Options = {
  agenda: boolean
  decisions: boolean
  actions: boolean
  notes: boolean
  report: boolean
}

export type EditorConfig = { directUploadUrl: string; blobUrlTemplate: string }

export type Urls = {
  index: string
  edit: string
  destroy: string
  agenda: string
  category: string | null
  createPoint: string
  reorder: string
  createAction: string
  createDecision: string
  newDecision: string
  updateNotes: string
  updateReport: string
  comments: string
}

export type GatheringInfo = {
  id: number
  title: string
  category: string | null
  status: { kind: StatusKind; label: string }
  when: string
  dayLine: string
  timeLine: string
  startsAt: string
  endsAt: string
  location: string | null
  teams: string[]
  nextOfCategory: { title: string; url: string } | null
}

export type PageProps = {
  gathering: GatheringInfo
  options: Options
  lists: AgendaList[]
  postponedNotes: { id: number; title: string; html: string | null; target: { label: string; url: string } | null }[]
  futureGatherings: { id: number; label: string }[]
  actions: GatheringAction[]
  decisions: Decision[]
  notesHtml: string | null
  reportHtml: string | null
  comments: Comment[]
  people: Person[]
  // Celles à qui on peut confier une action (réglage de leur fiche).
  actionPeople: Person[]
  editor: EditorConfig
  urls: Urls
}
