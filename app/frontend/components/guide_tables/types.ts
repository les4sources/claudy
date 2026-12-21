// Les tableaux d'une section du Guide (Michael 2026-12-17) : ce que la page
// reçoit de `Guide::SectionProps` / `Guide::Tables::Payload`, en camelCase.
import type { AvatarPerson } from '../ui'

export type ColumnType = 'text' | 'long' | 'select' | 'person' | 'phone' | 'email' | 'money' | 'link' | 'folder'
export type Tint = 'blue' | 'green' | 'yellow' | 'red' | 'orange' | 'grey'

export type ChoiceOption = { label: string; tint: Tint }

export type Column = {
  id: string
  name: string
  type: ColumnType
  options: ChoiceOption[]
  width: number
}

// Une personne : l'id d'un Human de Claudy, ou un nom libre.
export type PersonValue = number | string
export type CellValue = string | PersonValue[] | undefined

export type Comment = { id: number; author: AvatarPerson; body: string; at: string }

export type Row = {
  id: number
  position: number
  values: Record<string, CellValue>
  comments: Comment[]
}

export type Table = {
  id: number
  title: string
  description: string
  columns: Column[]
  frozenColumns: number
  rows: Row[]
  editor: AvatarPerson | null
  editedOn: string
  urls: { update: string; rows: string; import: string; destroyRows: string; export: string }
}

export type Person = AvatarPerson & { id: number; active: boolean }

export type GuidePageLink = { id: number; title: string; section: string | null; url: string; empty: boolean }

// Ce que la grille partage avec ses cellules et la fiche d'une ligne.
export type TableContext = {
  people: Person[]
  pages: GuidePageLink[]
  canWrite: boolean
  createPage: (title: string) => Promise<GuidePageLink | null>
}
