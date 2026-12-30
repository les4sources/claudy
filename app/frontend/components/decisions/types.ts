// Une décision du registre, telle que `Decisions::PageProps` (Ruby) l'envoie.
import type { AvatarPerson } from '../ui'

export type Decision = {
  id: number
  title: string
  summary: string
  url: string
  takenAt: string
  recordedBy: AvatarPerson | null
  gathering: { name: string; url: string } | null
  project: { name: string; url: string } | null
  excerpt: string | null
}
