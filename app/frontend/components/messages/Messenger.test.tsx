import { act, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import type { Signal } from './cable'
import { Messenger } from './Messenger'
import { store } from './store'
import type { Conversation, Message, Person } from './types'

const wire = vi.hoisted(() => ({ signal: (_: Signal) => {}, state: (_: boolean) => {} }))
vi.mock('./cable', () => ({
  openCable: (on: { signal: (signal: Signal) => void; state: (up: boolean) => void }) => {
    Object.assign(wire, on)
    return { typing: vi.fn(), close: vi.fn() }
  },
}))

const person = (id: number, name: string, roles = ['sourcier']): Person => ({ id, name, initials: name[0], tone: 'sand', photo: null, roles, active: true })
const conversation = (id: number, extra: Partial<Conversation> = {}): Conversation => ({
  id, kind: 'channel', name: `Canal ${id}`, about: null, roles: ['sourcier'], people: [1, 2, 3], favorite: false, notify: 'all', lastRead: 100, unread: 0, hot: 0, lastAt: id, ...extra,
})
const message = (id: number, convId: number, extra: Partial<Message> = {}): Message => ({
  id, convId, parentId: null, key: null, by: 2, at: Date.now(), also: false, deleted: false, html: `<p>Message ${id}</p>`, text: `Message ${id}`, files: [], reacts: [],
  edited: false, forMe: false, kept: false, replies: 0, replyPeople: [], lastReplyAt: null, threadUnread: 0, followed: false, ...extra,
})

let conversations: Conversation[]
let sent: { path: string; method: string; body: Record<string, unknown> }[]
let answers: Record<string, (body: Record<string, unknown>) => unknown>
const state = () => ({ cursor: 1, conversations, threadsUnread: 0, savedCount: 0 })

const start = async () => {
  render(<Messenger />)
  await screen.findByRole('button', { name: /Ouvrir la messagerie/ })
}
const arrives = async (messages: Message[], after: Conversation[] = conversations) => {
  conversations = after
  answers['GET /sync'] = () => ({ ...state(), stale: false, messages })
  await act(async () => {
    wire.signal({ t: 'sync' })
    await store.sync()
  })
}
const openList = async () => {
  fireEvent.click(screen.getByRole('button', { name: /Ouvrir la messagerie/ }))
  return screen.findByRole('navigation', { name: 'Conversations' })
}

describe('Messenger', () => {
  beforeEach(() => {
    localStorage.clear()
    window.ResizeObserver ??= class { observe() {} unobserve() {} disconnect() {} } as never
    window.matchMedia ??= (() => ({ matches: false, addEventListener() {}, removeEventListener() {} })) as never
    Element.prototype.scrollIntoView ??= () => {}
    HTMLCanvasElement.prototype.getContext = (() => null) as never
    sent = []
    conversations = [conversation(1, { name: 'Les Sourciers' }), conversation(2, { name: 'Pôle accueil', favorite: true }), conversation(3, { kind: 'ping', name: null, people: [1, 2] })]
    answers = {
      'GET ': () => ({ ...state(), me: 1, roles: [{ key: 'sourcier', label: 'Sourcier', group: 'Sourciers' }], people: [person(1, 'Ana'), person(2, 'Basile'), person(3, 'Carine')], arrivals: [] }),
      'GET /sync': () => ({ ...state(), stale: false, messages: [] }),
      'GET /conversations/1': () => ({ messages: [message(99, 1)], more: false }),
      'GET /conversations/3': () => ({ messages: [message(98, 3)], more: false }),
    }
    vi.stubGlobal('fetch', async (url: string, options: RequestInit = {}) => {
      const path = url.replace('/messagerie', '').replace(/\?.*/, '')
      const method = options.method ?? 'GET'
      const body = options.body ? JSON.parse(options.body as string) : {}
      sent.push({ path, method, body })
      const answer = answers[`${method} ${path}`]
      return answer ? new Response(JSON.stringify(answer(body))) : new Response(null, { status: 204 })
    })
  })
  afterEach(() => {
    act(() => {
      store.close()
      store.toasts = []
      store.note = null
      store.rooms.clear()
      store.messages.clear()
      store.convs.clear()
      store.nav = { ...store.nav, conv: null, side: null, view: null, pane: 'list' }
      store.ready = false
    })
    vi.unstubAllGlobals()
  })

  it('compte sur la bulle ce qui nous vise, et marque d’un point le reste', async () => {
    conversations = [conversation(1, { unread: 4 }), conversation(3, { kind: 'ping', people: [1, 2], unread: 2, hot: 2 })]
    await start()
    expect(screen.getByRole('button', { name: 'Ouvrir la messagerie, 2 à lire' }).textContent).toBe('2')
  })

  it('range la liste : favoris en haut, puis canaux et pings', async () => {
    await start()
    const list = await openList()
    const text = list.textContent!
    const order = ['Favoris', 'Pôle accueil', 'Canaux', 'Les Sourciers', 'Pings', 'Basile'].map((word) => text.indexOf(word))
    expect(order.every((at) => at >= 0)).toBe(true)
    expect(order).toEqual([...order].sort((a, b) => a - b))
  })

  it('annonce un nouveau message par un toast, qui ouvre la conversation et la lit', async () => {
    await start()
    await arrives([message(101, 3)], [...conversations.slice(0, 2), { ...conversations[2], unread: 1, hot: 1 }])
    const toast = screen.getByText('Message 101').closest('.mg-toast')! as HTMLElement
    expect(toast.textContent).toContain('Basile')
    answers['GET /conversations/3'] = () => ({ messages: [message(98, 3), message(101, 3)], more: false })
    fireEvent.click(toast.querySelector('.mg-op')!)
    await waitFor(() => expect(sent.find((call) => call.path === '/conversations/3/read')?.body).toEqual({ last_id: 101 }))
    expect(document.querySelector('.mg-toast')).toBeNull()
    expect(document.querySelector('.mg-main')!.textContent).toContain('Message 101')
  })

  it('se tait pour ses propres messages, une conversation muette et une mention qui ne nous vise pas', async () => {
    conversations = [conversation(1, { notify: 'none' }), conversation(2, { notify: 'mentions' }), conversation(3)]
    await start()
    await arrives([message(101, 1), message(102, 2), message(103, 3, { by: 1 })])
    expect(document.querySelector('.mg-toast')).toBeNull()
    await arrives([message(104, 2, { forMe: true })])
    expect(document.querySelector('.mg-toast')!.textContent).toContain('te mentionne dans')
  })

  it('montre un message dès l’envoi, puis celui du serveur à sa place', async () => {
    await start()
    const list = await openList()
    fireEvent.click(within(list).getByText('Les Sourciers'))
    await screen.findByText('Message 99')
    let answer = (_: unknown) => {}
    answers['POST /conversations/1/messages'] = (body) => message(105, 1, { by: 1, key: body.key as string, html: '<p>Coucou</p>', text: 'Coucou' })
    const fetching = globalThis.fetch
    vi.stubGlobal('fetch', async (url: string, options?: RequestInit) => {
      if (options?.method === 'POST') await new Promise((go) => (answer = go))
      return fetching(url, options)
    })
    act(() => store.post(store.convs.get(1)!, '<p>Coucou</p>', []))
    expect(screen.getAllByText('Coucou')).toHaveLength(1)
    await waitFor(() => expect(store.rooms.get(1)!.ids).toEqual([99, -1]))
    await act(async () => answer(null))
    await waitFor(() => expect(store.rooms.get(1)!.ids).toEqual([99, 105]))
    expect(screen.getAllByText('Coucou')).toHaveLength(1)
  })

  it('garde un message refusé et propose de le renvoyer', async () => {
    await start()
    const list = await openList()
    fireEvent.click(within(list).getByText('Les Sourciers'))
    await screen.findByText('Message 99')
    const fetching = globalThis.fetch
    vi.stubGlobal('fetch', async (url: string, options?: RequestInit) => {
      if (options?.method === 'POST') throw new TypeError('hors ligne')
      return fetching(url, options)
    })
    act(() => store.post(store.convs.get(1)!, '<p>Coucou</p>', []))
    const again = await screen.findByRole('button', { name: /Réessayer|Renvoyer/ })
    vi.stubGlobal('fetch', fetching)
    answers['POST /conversations/1/messages'] = (body) => message(106, 1, { by: 1, key: body.key as string, html: '<p>Coucou</p>' })
    fireEvent.click(again)
    await waitFor(() => expect(store.rooms.get(1)!.ids).toEqual([99, 106]))
  })

  it('quitte une conversation dont on a perdu l’accès', async () => {
    await start()
    const list = await openList()
    fireEvent.click(within(list).getByText('Les Sourciers'))
    await screen.findByText('Message 99')
    await arrives([], conversations.slice(1))
    expect(screen.getByText('Tu n’as plus accès à cette conversation.')).toBeTruthy()
    expect(screen.queryByText('Message 99')).toBeNull()
  })
})
