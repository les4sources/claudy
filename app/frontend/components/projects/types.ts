// Les morceaux communs aux écrans des projets (`Projects::*Props`, Rails).
import type { AvatarPerson, EditorUrls, SelectOption, StatusKind } from '../ui'
import type { ThreadProps } from '../comments/CommentThread'

export type Due = { label: string; late: boolean } | null
export type Linked = { name: string; url: string }
export type Person = AvatarPerson & { id: number }
// Qui a fait la chose ; `me` : c'est la personne qui regarde.
export type Author = AvatarPerson & { me: boolean }

export type TaskRow = { id: number; name: string; url: string; due: Due }
export type Task = TaskRow & {
  done: boolean
  inProgress: boolean
  sortDate: string | null
  humans: (Person & { me: boolean })[]
  mine: boolean
  descriptionHtml: string | null
  editUrl: string
  takeUrl: string
  talkUrl: string
  messagesCount: number
}
export type TaskGroup = { id: number; name: string; url: string; tasks: Task[] }
export type TaskFilter = 'open' | 'mine' | 'free' | 'done'

export type FeedRow = { who: Author; verb: string; what: string | null; at: string; quote: string | null; url: string | null }
export type Essentials = {
  lastVisit: string | null
  news: FeedRow[]
  earlier: FeedRow[]
  decisions: { id: number; title: string; url: string; at: string }[]
  // Rien encore : l'écran dit par où commencer.
  empty: boolean
}

export type TopicRow = { id: number; title: string; url: string; who: Author; excerpt: string | null; at: string; unread: number; decided: boolean }
export type Topic = {
  id: number
  title: string
  url: string
  thread: ThreadProps
  decisions: { id: number; text: string; url: string }[]
  task: Linked | null
  agenda: Linked | null
  // Le rassemblement où on pourrait en parler ; vide s'il n'y en a pas.
  nextGathering: string | null
  taskUrl: string
  decisionUrl: string
  agendaUrl: string
}

export type NoteRow = { id: number; title: string; url: string; who: Author; at: string; fresh: boolean; excerpt: string | null }
export type Note = {
  id: number
  title: string
  html: string | null
  editableHtml: string
  // La note vient d'être créée : on l'écrit tout de suite.
  writing: boolean
  who: Author
  at: string
  former: { id: number; title: string; who: Author; at: string; html: string }[]
  url: string
  restoreUrl: string
  editor: EditorUrls
}

export type ProjectDocument = { id: number; name: string; url: string; kind: string; who: Author; at: string }

export type View = 'now' | 'tasks' | 'topics' | 'notes' | 'documents'

export type Space = {
  project: { id: number; name: string; status: { kind: StatusKind; label: string } | null; team: Linked | null; due: Due; carriers: (Person & { me: boolean })[] }
  point: { body: string | null; author?: Author; at?: string; stale: string | false | null }
  // Arrivé par le rappel de la cloche : le point s'écrit tout de suite.
  pointing: boolean
  view: View
  tabs: { key: View; label: string; href: string; count?: number; fresh?: boolean; current: boolean }[]
  bundles: SelectOption[]
  draft: { taskId: number; title: string } | null
  urls: Record<'index' | 'show' | 'edit' | 'carrier' | 'points' | 'topics' | 'notes' | 'documents' | 'tasks' | 'bundles' | 'freeTasks' | 'topicList' | 'noteList', string>
  // Le contenu de l'onglet ouvert, et lui seul.
  now?: Essentials
  groups?: TaskGroup[]
  filter?: TaskFilter
  openTask?: number | null
  topics?: TopicRow[]
  topic?: Topic | null
  notes?: NoteRow[]
  note?: Note | null
  documents?: ProjectDocument[]
  folder?: Linked | null
}
