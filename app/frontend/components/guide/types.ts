// Le Guide, tel que `Guide::HomeProps`, `PageProps` et `FormProps` (Ruby) l'envoient.
import type { AvatarPerson } from '../ui'

export type GuideLinkTo = { id: number; title: string; url: string }
export type Section = { title: string; url: string }
export type Heading = { level: number; text: string; anchor: string }

export type ChapterIdentity = { id: number; title: string; section: Section & { draft: boolean } }

export type Version = {
  id: number
  number: number
  current: boolean
  url: string
  restoreUrl: string
  by: AvatarPerson
  at: string
  viaClaude: boolean
  summary: string | null
  oldTitle: string | null
}

export type ChapterUrls = { root: string; show: string; history: string; drafts: string }
