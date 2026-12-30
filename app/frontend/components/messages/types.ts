import type { AvatarPerson } from '../ui'

// Ce que `Chat::Payload` envoie (JSON, clés déjà en camelCase).
export type Person = { id: number; name: string; initials: string; tone: string; photo: string | null; roles: string[]; active: boolean }
// `group` : le rôle au pluriel, pour un canal ouvert à toutes ces personnes.
export type Role = { key: string; label: string; group: string }
export type Notify = 'all' | 'mentions' | 'none'

export type Conversation = {
  id: number
  kind: 'channel' | 'private' | 'ping'
  name: string | null
  about: string | null
  roles: string[]
  people: number[]
  favorite: boolean
  notify: Notify
  lastRead: number
  unread: number
  // Ce qui nous vise : tout un ping, les mentions d'un canal.
  hot: number
  lastAt: number
}

export type FileKind = 'image' | 'video' | 'pdf' | 'doc'
export type MessageFile = { id: number | string; kind: FileKind; name: string; size: number; width: number | null; height: number | null; src: string; preview: string | null }
export type Reaction = { emoji: string; who: number[] }

export type Message = {
  // Négatif tant que le serveur ne l'a pas enregistré.
  id: number
  convId: number
  parentId: number | null
  key: string | null
  by: number | null
  at: number
  also: boolean
  deleted: boolean
  html: string
  text: string
  files: MessageFile[]
  reacts: Reaction[]
  edited: boolean
  forMe: boolean
  kept: boolean
  replies: number
  replyPeople: number[]
  lastReplyAt: number | null
  threadUnread: number
  followed: boolean
  state?: 'sending' | 'failed'
}

export type State = { cursor: number; conversations: Conversation[]; threadsUnread: number; savedCount: number }
export type Boot = State & { me: number; roles: Role[]; people: Person[]; arrivals: Message[] }
export type Sync = State & { stale: boolean; messages: Message[]; people?: Person[] }
export type Page = { messages: Message[]; more: boolean }
export type ThreadPage = { root: Message; replies: Message[] }
export type ThreadCard = { root: Message; tail: Message[] }

export const asAvatar = (person: Person): AvatarPerson => ({ name: person.name, initials: person.initials, tone: person.tone, photoUrl: person.photo })
