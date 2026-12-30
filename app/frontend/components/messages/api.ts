import type { Boot, Conversation, Message, Notify, Page, Sync, ThreadCard, ThreadPage } from './types'

// Les adresses de la messagerie (`Chat::*Controller`), en JSON.
export class ApiError extends Error {
  constructor(message: string, readonly status: number) {
    super(message)
  }
}

async function call<T>(method: string, path: string, body?: unknown): Promise<T> {
  const response = await fetch(`/messagerie${path}`, {
    method,
    credentials: 'same-origin',
    headers: {
      Accept: 'application/json',
      'X-CSRF-Token': document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? '',
      ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  }).catch(() => {
    throw new ApiError('Pas de connexion pour l’instant.', 0)
  })
  if (response.status === 204) return undefined as T
  const data = await response.json().catch(() => null)
  if (!response.ok || data === null) throw new ApiError((data as { error?: string } | null)?.error ?? 'Ça n’a pas marché, réessaie.', response.status)
  return data as T
}

type Saved = { id: number; conversations: Conversation[] }
export type ChannelInput = { name: string; about: string; kind: 'channel' | 'private'; roles: string[]; people: number[] }
export type SentFile = { signed_id: string; preview_id?: string; name: string; width?: number; height?: number }
export type MessageInput = { html: string; files: SentFile[]; key: string; parent_id?: number; also?: boolean }

export const api = {
  boot: () => call<Boot>('GET', ''),
  sync: (since: number) => call<Sync>('GET', `/sync?since=${since}`),
  search: (text: string) => call<{ messages: Message[] }>('GET', `/recherche?q=${encodeURIComponent(text)}`),
  threads: () => call<{ threads: ThreadCard[] }>('GET', '/fils'),
  saved: () => call<{ messages: Message[] }>('GET', '/mis-de-cote'),
  page: (id: number, where: { before?: number; around?: number } = {}) => call<Page>('GET', `/conversations/${id}?${new URLSearchParams(Object.entries(where).map(([key, value]) => [key, String(value)]))}`),
  files: (id: number) => call<{ messages: Message[] }>('GET', `/conversations/${id}/files`),
  ping: (people: number[]) => call<Saved>('POST', '/pings', { people }),
  saveChannel: (input: ChannelInput, id?: number) => call<Saved>(id ? 'PATCH' : 'POST', `/conversations${id ? `/${id}` : ''}`, input),
  read: (id: number, last: number) => call<void>('PATCH', `/conversations/${id}/read`, { last_id: last }),
  settings: (id: number, settings: { favorite?: boolean; notify?: Notify }) => call<void>('PATCH', `/conversations/${id}/settings`, settings),
  post: (id: number, input: MessageInput) => call<Message>('POST', `/conversations/${id}/messages`, input),
  edit: (id: number, html: string) => call<Message>('PATCH', `/messages/${id}`, { html }),
  remove: (id: number) => call<Message>('DELETE', `/messages/${id}`),
  restore: (id: number) => call<Message>('PATCH', `/messages/${id}/restore`),
  unread: (id: number) => call<void>('PATCH', `/messages/${id}/unread`),
  react: (id: number, emoji: string) => call<Message>('POST', `/messages/${id}/react`, { emoji }),
  keep: (id: number, keep: boolean) => call<void>(keep ? 'POST' : 'DELETE', `/messages/${id}/mis-de-cote`),
  thread: (id: number) => call<ThreadPage>('GET', `/messages/${id}/thread`),
  readThread: (id: number, last: number) => call<void>('PATCH', `/messages/${id}/thread/read`, { last_id: last }),
}
