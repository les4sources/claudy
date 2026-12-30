import { useSyncExternalStore } from 'react'

import { api, ApiError, type ChannelInput } from './api'
import { openCable, type Cable, type Signal } from './cable'
import { plain } from './format'
import type { Conversation, Message, Notify, Person, Role, State, Sync, ThreadCard } from './types'
import { readable, type Upload } from './uploads'

export type Side = { kind: 'info' } | { kind: 'thread'; id: number }
export type Nav = { open: boolean; size: 'compact' | 'wide'; pane: 'list' | 'main' | 'side'; conv: number | null; view: 'threads' | 'saved' | null; side: Side | null; edit: number | null }
export type Modal =
  | { kind: 'ping' }
  | { kind: 'channel'; conversation?: Conversation }
  | { kind: 'sheet'; message: number; thread: boolean }
  | { kind: 'emoji'; done: (emoji: string) => void }
  | { kind: 'link'; text: string; href: string; done: (text: string, href: string) => void }
  | { kind: 'look'; message: Message; index: number }
// Ce qui s'ouvre à côté d'un bouton : les gestes d'un message, les emojis.
export type Pop = { anchor: HTMLElement; message?: number } & ({ kind: 'menu'; message: number } | { kind: 'emoji'; done: (emoji: string) => void })
export type Toasted = { key: string; message: Message; count: number }
type Room = { ids: number[]; more: boolean; loaded: boolean; failed: boolean }
// Où placer la vue : au bas, à la ligne « Nouveau », ou sur un message précis.
export type Jump = { to: 'end' | 'new' | number; n: number }
type Memory = { size?: Nav['size']; shut?: Record<string, boolean>; drafts?: Record<string, string>; toasted?: number; me?: number }

const MEMORY = 'claudy.messagerie'
export const isPending = (id: number) => id < 0
// Ce qui n'est pas encore enregistré vient après le reste, dans l'ordre d'envoi.
const rank = (id: number) => (id > 0 ? id : 1e15 - id)

// Tout l'état de la messagerie, hors de React : la coquille reste montée d'un
// écran à l'autre, la bulle et la fenêtre lisent le même objet. `useStore` les
// redessine à chaque `changed()`. Un message n'est jamais modifié sur place, il
// est remplacé : seules les lignes touchées se redessinent.
export class Store {
  ready = false
  me = 0
  roles: Role[] = []
  people = new Map<number, Person>()
  convs = new Map<number, Conversation>()
  messages = new Map<number, Message>()
  rooms = new Map<number, Room>()
  threads = new Map<number, Room>()
  threadsUnread = 0
  savedCount = 0
  threadCards: ThreadCard[] | null = null
  savedList: number[] | null = null
  nav: Nav = { open: false, size: 'compact', pane: 'list', conv: null, view: null, side: null, edit: null }
  phone = false
  cols = 1
  query = ''
  shut: Record<string, boolean> = {}
  drafts: Record<string, string> = {}
  uploads = new Map<string, Upload[]>()
  lines = new Map<number, number>()
  typing = new Map<string, { by: number; until: number }>()
  modal: Modal | null = null
  pop: Pop | null = null
  toasts: Toasted[] = []
  note: { text: string; undo?: () => void; n: number } | null = null
  jump: Jump = { to: 'end', n: 0 }
  threadJump: Jump = { to: 'end', n: 0 }
  flash: { id: number; n: number } | null = null
  focus = { key: '', n: 0 }

  private version = 0
  private listeners = new Set<() => void>()
  private cursor = 0
  private since = 0
  private temp = 0
  private outgoing = new Map<number, { files: Upload[]; key: string }>()
  private line: Promise<unknown> = Promise.resolve()
  private cable: Cable | null = null
  private live = false
  private syncing: Promise<void> | null = null
  private again = false
  private seen = new Set<number>()
  private lastTyping = 0

  constructor() {
    const memory = this.recall()
    this.nav.size = memory.size ?? 'compact'
    this.shut = memory.shut ?? {}
    this.drafts = memory.drafts ?? {}
  }

  subscribe = (listener: () => void) => {
    this.listeners.add(listener)
    return () => void this.listeners.delete(listener)
  }
  snapshot = () => this.version
  changed = () => {
    this.version++
    this.listeners.forEach((listener) => listener())
  }

  private recall(): Memory {
    try {
      return JSON.parse(localStorage.getItem(MEMORY) ?? '{}') as Memory
    } catch {
      return {}
    }
  }
  private remember(part: Memory) {
    try {
      localStorage.setItem(MEMORY, JSON.stringify({ ...this.recall(), ...part }))
    } catch {
      // Navigation privée, mémoire pleine : on s'en passe.
    }
  }

  // --- Se brancher, se mettre à jour ---

  // Rend de quoi se débrancher. Le temps réel passe par `/cable` ; quand il est
  // coupé (réseau, veille), on relit à intervalle régulier.
  connect(): () => void {
    let closed = false
    const boot = () =>
      api.boot().then(
        (data) => {
          if (closed) return
          this.me = data.me
          // Le brouillon d'une autre personne sur le même ordinateur ne reste pas.
          if ((this.recall().me ?? data.me) !== data.me) {
            this.drafts = {}
            this.remember({ drafts: {}, toasted: 0 })
          }
          this.remember({ me: data.me })
          this.roles = data.roles
          this.setPeople(data.people)
          this.take(data)
          this.since = data.cursor
          this.ready = true
          this.greet(data.arrivals)
          this.changed()
          this.cable = openCable({ signal: this.receive, state: this.setLive })
        },
        (error: ApiError) => {
          // Sans réseau on réessaie ; une session finie, elle, ne revient pas seule.
          if (!closed && (error.status === 0 || error.status >= 500)) window.setTimeout(boot, 15000)
        },
      )
    void boot()

    let ticks = 0
    const timer = window.setInterval(() => {
      ticks++
      this.expireTyping()
      const every = this.live ? 24 : document.hidden ? 12 : 4
      if (this.ready && ticks % every === 0) void this.sync()
    }, 5000)
    const back = () => {
      if (document.hidden || !this.ready) return
      void this.sync()
      this.readShown()
    }
    const online = () => {
      if (!this.ready) return
      void this.sync()
      this.outgoing.forEach((_, id) => this.messages.get(id)?.state === 'failed' && this.retry(id))
    }
    document.addEventListener('visibilitychange', back)
    window.addEventListener('focus', back)
    window.addEventListener('online', online)
    return () => {
      closed = true
      window.clearInterval(timer)
      document.removeEventListener('visibilitychange', back)
      window.removeEventListener('focus', back)
      window.removeEventListener('online', online)
      this.cable?.close()
      this.cable = null
    }
  }

  private setLive = (up: boolean) => {
    this.live = up
    // Ce qui est passé pendant la coupure.
    if (up) void this.sync()
  }

  private receive = (signal: Signal) => {
    if (signal.t === 'sync') return void this.sync()
    this.typing.set(typingKey(signal.conversation, signal.thread), { by: signal.by, until: Date.now() + 5000 })
    this.changed()
  }

  private expireTyping() {
    const before = this.typing.size
    this.typing.forEach((typing, key) => typing.until < Date.now() && this.typing.delete(key))
    if (this.typing.size !== before) this.changed()
  }

  // Une seule lecture à la fois ; ce qui arrive entre-temps en demande une autre.
  sync(): Promise<void> {
    if (this.syncing) {
      this.again = true
      return this.syncing
    }
    this.syncing = api
      .sync(this.cursor)
      .then((data) => this.merge(data))
      .catch(() => {})
      .finally(() => {
        this.syncing = null
        if (this.again) {
          this.again = false
          void this.sync()
        }
      })
    return this.syncing
  }

  private merge(data: Sync) {
    if (data.people) this.setPeople(data.people)
    const known = new Set(this.messages.keys())
    const threads = this.threadsUnread
    const saved = this.savedCount
    this.take(data)
    if (data.stale) this.reload()
    this.put(data.messages)
    const fresh = data.messages.filter((message) => !known.has(message.id) && !this.seen.has(message.id) && message.at >= this.since)
    fresh.forEach((message) => this.arrive(message))
    if (this.threadsUnread === 0) this.messages.forEach((message) => message.threadUnread && this.messages.set(message.id, { ...message, threadUnread: 0 }))
    if (this.nav.open && this.nav.view === 'threads' && (threads !== this.threadsUnread || data.messages.some((message) => message.parentId))) void this.loadThreads()
    if (this.nav.open && this.nav.view === 'saved' && saved !== this.savedCount) void this.loadSaved()
    this.leaveClosed()
    this.changed()
  }

  private take(data: State) {
    this.cursor = data.cursor
    this.threadsUnread = data.threadsUnread
    this.savedCount = data.savedCount
    this.setConvs(data.conversations)
  }

  private setConvs(list: Conversation[]) {
    const before = this.convs
    this.convs = new Map(
      list.map((next) => {
        const old = before.get(next.id)
        // Ma lecture est peut-être encore en route : elle ne revient pas en arrière.
        return [next.id, old && old.lastRead > next.lastRead ? { ...next, lastRead: old.lastRead, unread: old.unread, hot: old.hot } : next]
      }),
    )
  }

  private setPeople(list: Person[]) {
    this.people = new Map(list.map((person) => [person.id, person]))
  }

  // Trop de retard pour rattraper message par message : on relit ce qui se voit.
  private reload() {
    this.rooms.clear()
    this.threads.clear()
    if (this.nav.conv) void this.loadRoom(this.nav.conv)
    if (this.nav.side?.kind === 'thread') void this.loadThread(this.nav.side.id)
  }

  // On vient de perdre l'accès à la conversation ouverte.
  private leaveClosed() {
    if (this.nav.conv === null || this.convs.has(this.nav.conv)) return
    this.nav = { ...this.nav, conv: null, side: null, pane: 'list', edit: null }
    this.say('Tu n’as plus accès à cette conversation.')
  }

  // --- Ranger les messages reçus ---

  private put(list: Message[]) {
    for (const message of list) {
      if (message.key && message.id > 0) this.settle(message)
      this.messages.set(message.id, message)
      const gone = message.deleted && message.replies === 0
      if (!message.parentId || message.also) this.place(this.rooms.get(message.convId), message, gone)
      if (message.parentId) this.place(this.threads.get(message.parentId), message, gone)
    }
  }

  private place(room: Room | undefined, message: Message, gone: boolean) {
    if (!room) return
    const has = room.ids.includes(message.id)
    if (gone) {
      if (has) room.ids = room.ids.filter((id) => id !== message.id)
      return
    }
    // Plus ancien que la page chargée : il viendra en remontant.
    if (has || (room.loaded && room.more && message.id > 0 && message.id < (room.ids[0] ?? 0))) return
    room.ids = [...room.ids, message.id].sort((a, b) => rank(a) - rank(b))
  }

  // Le message enregistré prend la place de celui qu'on avait montré d'avance.
  private settle(saved: Message) {
    for (const [id, { key }] of this.outgoing) {
      if (key !== saved.key) continue
      this.outgoing.delete(id)
      this.messages.delete(id)
      for (const room of [this.rooms.get(saved.convId), saved.parentId ? this.threads.get(saved.parentId) : undefined]) {
        if (room) room.ids = room.ids.filter((other) => other !== id)
      }
      this.seen.add(saved.id)
    }
  }

  async loadRoom(id: number, around?: number): Promise<void> {
    const room: Room = this.rooms.get(id) ?? { ids: [], more: true, loaded: false, failed: false }
    this.rooms.set(id, room)
    room.failed = false
    const conv = this.convs.get(id)
    // Beaucoup à lire : la page s'ouvre là où on s'était arrêté.
    const from = around ?? (conv && conv.unread > 40 ? conv.lastRead : undefined)
    try {
      const page = await api.page(id, from ? { around: from } : {})
      room.loaded = true
      room.more = page.more
      if (around) room.ids = room.ids.filter((other) => other < 0)
      this.put(page.messages)
      room.ids = room.ids.filter((other) => other < 0 || other >= (page.messages[0]?.id ?? 0))
    } catch (error) {
      room.failed = true
      this.fail(error)
    }
    this.changed()
  }

  private loadingOlder = false
  async loadOlder(id: number): Promise<void> {
    const room = this.rooms.get(id)
    if (!room?.loaded || !room.more || this.loadingOlder) return
    this.loadingOlder = true
    try {
      const page = await api.page(id, { before: room.ids[0] })
      room.more = false
      this.put(page.messages)
      room.more = page.more
      this.changed()
    } catch {
      // On réessaiera au prochain défilement.
    }
    this.loadingOlder = false
  }

  async loadThread(id: number): Promise<void> {
    const room: Room = this.threads.get(id) ?? { ids: [], more: false, loaded: false, failed: false }
    this.threads.set(id, room)
    try {
      const page = await api.thread(id)
      room.loaded = true
      this.put([page.root, ...page.replies])
    } catch (error) {
      room.failed = true
      this.fail(error)
    }
    this.changed()
  }

  async loadThreads(): Promise<void> {
    try {
      const { threads } = await api.threads()
      this.put(threads.flatMap((card) => [card.root, ...card.tail]))
      this.threadCards = threads
      this.changed()
    } catch (error) {
      this.fail(error)
    }
  }

  async loadSaved(): Promise<void> {
    try {
      const { messages } = await api.saved()
      this.put(messages)
      this.savedList = messages.map((message) => message.id)
      this.changed()
    } catch (error) {
      this.fail(error)
    }
  }

  // --- Lire, être prévenu ---

  title(conv: Conversation): string {
    if (conv.kind !== 'ping') return conv.name ?? ''
    return this.others(conv).map((person) => person.name).join(', ') || 'Conversation'
  }
  others = (conv: Conversation): Person[] => conv.people.filter((id) => id !== this.me).flatMap((id) => this.people.get(id) ?? [])
  members = (conv: Conversation): Person[] => conv.people.flatMap((id) => this.people.get(id) ?? [])
  roleLabels = (keys: string[]) => this.roles.filter((role) => keys.includes(role.key)).map((role) => role.group).join(', ')
  person = (id: number | null): Person =>
    (id !== null && this.people.get(id)) || { id: 0, name: 'Ancien compte', initials: '?', tone: 'sand', photo: null, roles: [], active: false }

  // Ce que la bulle compte : pings, mentions, réponses dans mes fils.
  get waiting(): number {
    let count = this.threadsUnread
    this.convs.forEach((conv) => (count += conv.hot))
    return count
  }
  get murmur(): boolean {
    return [...this.convs.values()].some((conv) => conv.notify !== 'none' && conv.unread > 0)
  }

  // Cette conversation est-elle sous les yeux ?
  shows(id: number): boolean {
    const { open, view, conv, side, pane } = this.nav
    return open && !view && conv === id && (this.cols > 1 ? !(this.cols === 2 && side) : pane === 'main')
  }
  showsThread(id: number): boolean {
    const { open, side, pane } = this.nav
    return open && side?.kind === 'thread' && side.id === id && (this.cols > 1 || pane === 'side')
  }

  private arrive(message: Message) {
    this.seen.add(message.id)
    this.typing.delete(typingKey(message.convId, message.parentId))
    const conv = this.convs.get(message.convId)
    if (!conv || message.by === this.me || message.deleted) return
    if (message.parentId && this.showsThread(message.parentId)) {
      if (!document.hidden) this.readThread(message.parentId)
      return
    }
    const inChannel = !message.parentId || message.also
    if (inChannel && this.shows(conv.id)) {
      if (!document.hidden) this.markRead(conv)
      return
    }
    if (inChannel && message.id <= conv.lastRead) return
    if (this.shouldTell(conv, message)) this.toast(message)
  }

  private shouldTell(conv: Conversation, message: Message): boolean {
    if (conv.notify === 'none') return false
    if (message.parentId) return message.followed || message.forMe
    return conv.notify === 'all' || message.forMe
  }

  // Ce qui est arrivé pendant l'absence : annoncé une fois, à l'ouverture.
  private greet(arrivals: Message[]) {
    const last = this.recall().toasted ?? 0
    const fresh = arrivals.filter((message) => message.id > last)
    this.put(fresh)
    fresh.reverse().forEach((message) => this.toast(message))
  }

  // Un toast par conversation : s'il en arrive d'autres, il compte.
  private toast(message: Message) {
    const key = toastKey(message)
    const count = (this.toasts.find((toast) => toast.key === key)?.count ?? 0) + 1
    this.toasts = [...this.toasts.filter((toast) => toast.key !== key), { key, message, count }].slice(this.phone ? -1 : -3)
    this.remember({ toasted: Math.max(this.recall().toasted ?? 0, message.id) })
  }
  dropToast = (key: string) => {
    if (!this.toasts.some((toast) => toast.key === key)) return
    this.toasts = this.toasts.filter((toast) => toast.key !== key)
    this.changed()
  }

  private markRead(conv: Conversation) {
    const last = Math.max(conv.lastRead, ...(this.rooms.get(conv.id)?.ids ?? []))
    const needed = conv.unread > 0 || conv.hot > 0
    this.toasts = this.toasts.filter((toast) => toast.key !== `c${conv.id}`)
    if (!needed && last === conv.lastRead) return
    this.convs.set(conv.id, { ...conv, lastRead: last, unread: 0, hot: 0 })
    this.quietly(api.read(conv.id, last))
  }

  private readThread(id: number) {
    const last = Math.max(0, ...(this.threads.get(id)?.ids ?? []))
    const root = this.messages.get(id)
    this.toasts = this.toasts.filter((toast) => toast.key !== `t${id}`)
    if (!root || !last) return
    this.threadsUnread = Math.max(0, this.threadsUnread - root.threadUnread)
    this.messages.set(id, { ...root, threadUnread: 0 })
    if (root.followed) this.quietly(api.readThread(id, last))
  }

  // Revenu sur l'onglet : ce qui est arrivé sous les yeux de personne se lit.
  private readShown() {
    const conv = this.nav.conv === null ? undefined : this.convs.get(this.nav.conv)
    if (conv && this.shows(conv.id) && conv.unread > 0) this.enter(conv, 'keep')
    if (this.nav.side?.kind === 'thread' && this.showsThread(this.nav.side.id)) this.readThread(this.nav.side.id)
    this.changed()
  }

  // Pose la ligne « Nouveau » et marque tout comme lu.
  private enter(conv: Conversation, jump: 'move' | 'keep' = 'move') {
    const ids = this.rooms.get(conv.id)?.ids ?? []
    const first = conv.unread > 0 ? ids.find((id) => id > conv.lastRead && this.messages.get(id)?.by !== this.me) : undefined
    if (first) this.lines.set(conv.id, first)
    this.markRead(conv)
    if (jump === 'move') this.jump = { to: first ? 'new' : 'end', n: this.jump.n + 1 }
  }

  // --- Aller quelque part ---

  private go(part: Partial<Nav>) {
    this.nav = { ...this.nav, ...part }
  }
  private focusOn(key: string) {
    this.focus = { key, n: this.focus.n + 1 }
  }
  setLayout(width: number) {
    const phone = width <= 760
    const room = phone ? 0 : this.nav.size === 'compact' ? 430 : Math.min(1240, width - 112)
    const cols = room < 640 ? 1 : room < 1040 ? 2 : 3
    if (phone === this.phone && cols === this.cols) return
    this.phone = phone
    this.cols = cols
    this.changed()
  }

  open = () => {
    this.go({ open: true, pane: this.cols > 1 && this.nav.conv ? 'main' : 'list' })
    this.toasts = []
    const conv = this.nav.conv === null ? undefined : this.convs.get(this.nav.conv)
    if (conv && this.shows(conv.id)) this.arriveIn(conv)
    if (this.nav.side?.kind === 'thread' && this.showsThread(this.nav.side.id)) this.readThread(this.nav.side.id)
    if (this.nav.view === 'threads') void this.loadThreads()
    if (this.nav.view === 'saved') void this.loadSaved()
    this.changed()
  }
  close = () => {
    this.pop = null
    this.go({ open: false, edit: null })
    this.changed()
  }
  resize = (width: number) => {
    const size = this.nav.size === 'wide' ? 'compact' : 'wide'
    this.remember({ size })
    this.go({ size })
    this.setLayout(width)
    const { conv, view, side } = this.nav
    if (size === 'wide' && conv === null && !view) {
      const list = [...this.convs.values()]
      const first = list.find((item) => item.favorite) ?? list.find((item) => item.kind !== 'ping') ?? list[0]
      if (first) return this.openConv(first.id)
    }
    if (size === 'compact') this.go({ pane: side ? 'side' : conv !== null || view ? 'main' : 'list' })
    else if (conv !== null && !view && this.shows(conv)) this.enter(this.convs.get(conv)!)
    this.changed()
  }
  toList = () => {
    this.go({ pane: 'list', side: null, edit: null })
    this.changed()
  }
  toConv = () => {
    this.go({ pane: 'main', side: null })
    const conv = this.nav.conv === null ? undefined : this.convs.get(this.nav.conv)
    if (conv && !this.nav.view && this.cols < 3) this.arriveIn(conv)
    this.changed()
  }

  // Un pas en arrière, au téléphone.
  back = () => {
    if (this.nav.pane === 'side') this.toConv()
    else if (this.nav.pane === 'main') this.toList()
    else this.close()
  }

  private arriveIn(conv: Conversation) {
    const room = this.rooms.get(conv.id)
    if (room?.loaded) return this.enter(conv)
    void this.loadRoom(conv.id).then(() => {
      const now = this.convs.get(conv.id)
      if (!now || !this.shows(conv.id) || !this.rooms.get(conv.id)?.loaded) return
      this.enter(now)
      this.changed()
    })
  }

  openConv = (id: number, focus = true) => {
    const conv = this.convs.get(id)
    if (!conv) return
    this.query = ''
    if (this.nav.conv !== id) this.lines.delete(id)
    this.go({ open: true, conv: id, view: null, side: null, pane: 'main', edit: null })
    this.arriveIn(conv)
    if (focus) this.focusOn(`c${id}`)
    this.changed()
  }

  openThread = (id: number, focus = true) => {
    const message = this.messages.get(id)
    if (!message) return
    const root = message.parentId ?? message.id
    if (this.nav.conv !== message.convId) this.go({ conv: message.convId, view: this.cols === 3 ? this.nav.view : null })
    this.query = ''
    this.go({ open: true, side: { kind: 'thread', id: root }, pane: 'side', edit: null })
    this.toasts = this.toasts.filter((toast) => toast.key !== `t${root}`)
    const conv = this.convs.get(message.convId)
    if (conv && this.cols === 3 && !this.nav.view && !this.rooms.get(conv.id)?.loaded) this.arriveIn(conv)
    this.threadJump = { to: 'end', n: this.threadJump.n + 1 }
    void this.loadThread(root).then(() => {
      if (!this.showsThread(root)) return
      this.readThread(root)
      this.threadJump = { to: 'end', n: this.threadJump.n + 1 }
      this.changed()
    })
    if (focus) this.focusOn(`t${root}`)
    this.changed()
  }

  openView = (view: 'threads' | 'saved') => {
    this.go({ view, side: null, pane: 'main', edit: null })
    void (view === 'threads' ? this.loadThreads() : this.loadSaved())
    this.changed()
  }

  toggleInfo = () => {
    if (this.nav.side?.kind === 'info') return this.toConv()
    this.go({ side: { kind: 'info' }, pane: 'side' })
    this.changed()
  }

  // Un message retrouvé, montré à sa place.
  goTo = async (message: Message) => {
    this.put([message])
    if (message.parentId && !message.also) {
      this.openThread(message.id, false)
      await this.loadThread(message.parentId)
      this.threadJump = { to: message.id, n: this.threadJump.n + 1 }
    } else {
      this.openConv(message.convId, false)
      const room = this.rooms.get(message.convId)
      if (!room?.loaded || (room.ids.find((id) => id > 0) ?? Infinity) >= message.id) await this.loadRoom(message.convId, message.id)
      this.jump = { to: message.id, n: this.jump.n + 1 }
    }
    this.flash = { id: message.id, n: (this.flash?.n ?? 0) + 1 }
    this.changed()
  }

  openToast = (toast: Toasted) => {
    this.dropToast(toast.key)
    if (toast.message.parentId && !toast.message.also) this.openThread(toast.message.id)
    else this.openConv(toast.message.convId)
  }

  pingWith = async (people: number[]) => {
    const all = [this.me, ...people]
    const known = [...this.convs.values()].find((conv) => conv.kind === 'ping' && conv.people.length === all.length && all.every((id) => conv.people.includes(id)))
    if (known) return this.openConv(known.id)
    try {
      const { id, conversations } = await api.ping(people)
      this.setConvs(conversations)
      this.openConv(id)
    } catch (error) {
      this.fail(error)
    }
  }

  // --- Écrire ---

  post = (conv: Conversation, html: string, files: Upload[], thread?: { root: number; also: boolean }) => {
    const id = --this.temp
    const key = globalThis.crypto?.randomUUID?.() ?? `${Date.now()}-${Math.random()}`
    const message: Message = {
      id, convId: conv.id, parentId: thread?.root ?? null, key, by: this.me, at: Date.now(), also: thread?.also ?? false, deleted: false,
      html: html.replace(/^(<p>(<br[^>]*>|\s)*<\/p>)+|(<p>(<br[^>]*>|\s)*<\/p>)+$/g, ''), text: plain(html), files: files.map((file) => file.asFile()), reacts: [], edited: false, forMe: false, kept: false,
      replies: 0, replyPeople: [], lastReplyAt: null, threadUnread: 0, followed: true, state: 'sending',
    }
    this.outgoing.set(id, { files, key })
    this.put([message])
    if (thread) this.threadJump = { to: 'end', n: this.threadJump.n + 1 }
    if (!thread) {
      this.lines.delete(conv.id)
      this.jump = { to: 'end', n: this.jump.n + 1 }
    }
    this.deliver(id)
    this.changed()
  }

  retry = (id: number) => {
    const message = this.messages.get(id)
    if (!message) return
    this.messages.set(id, { ...message, state: 'sending' })
    this.deliver(id)
    this.changed()
  }

  discard = (id: number) => {
    const message = this.messages.get(id)
    this.outgoing.delete(id)
    if (message) this.put([{ ...message, deleted: true, key: null }])
    this.messages.delete(id)
    this.changed()
  }

  private deliver(id: number) {
    const { files, key } = this.outgoing.get(id)!
    const send = async () => {
      const message = this.messages.get(id)
      if (!message) return
      try {
        const sent = await Promise.all(files.map((file) => file.ready()))
        const saved = await api.post(message.convId, { html: message.html, files: sent, key, ...(message.parentId ? { parent_id: message.parentId, also: message.also } : {}) })
        this.put([saved])
        const conv = this.convs.get(saved.convId)
        if (conv && (!saved.parentId || saved.also)) this.convs.set(conv.id, { ...conv, lastRead: Math.max(conv.lastRead, saved.id), lastAt: saved.at })
      } catch (error) {
        const now = this.messages.get(id)
        if (now) this.messages.set(id, { ...now, state: 'failed' })
        if (!(error instanceof ApiError) || error.status !== 0) this.fail(error)
      }
      this.changed()
    }
    // Les textes partent dans l'ordre où on les a écrits ; un gros fichier
    // n'arrête pas les suivants.
    if (files.length) void send()
    else this.line = this.line.then(send)
  }

  type = (conv: number, thread: number | null) => {
    if (Date.now() - this.lastTyping < 2500) return
    this.lastTyping = Date.now()
    this.cable?.typing(conv, thread)
  }
  typist(conv: number, thread: number | null = null): string | null {
    const typing = this.typing.get(typingKey(conv, thread))
    return typing && typing.by !== this.me ? this.person(typing.by).name : null
  }

  // Les fichiers en attente et le brouillon restent quand on change de canal.
  addFiles = async (key: string, files: Iterable<File>) => {
    const { Upload: Sent } = await import('./uploads')
    const list = await Promise.all([...files].map(readable))
    const now = this.uploads.get(key) ?? []
    if (now.length + list.length > 10) this.say('Dix fichiers au plus par message.')
    this.uploads.set(key, [...now, ...list.slice(0, 10 - now.length).map((file) => new Sent(file, this.changed))])
    this.focusOn(key)
    this.changed()
  }
  removeFile = (key: string, uid: string) => {
    this.uploads.set(key, (this.uploads.get(key) ?? []).filter((file) => file.uid !== uid))
    this.changed()
  }
  takeFiles(key: string): Upload[] {
    const files = this.uploads.get(key) ?? []
    this.uploads.delete(key)
    return files
  }
  setDraft = (key: string, html: string) => {
    const had = key in this.drafts
    if (html) this.drafts = { ...this.drafts, [key]: html }
    else if (had) this.drafts = Object.fromEntries(Object.entries(this.drafts).filter(([other]) => other !== key))
    this.remember({ drafts: this.drafts })
    if (had !== key in this.drafts) this.changed()
  }
  hasDraft = (key: string) => key in this.drafts || (this.uploads.get(key)?.length ?? 0) > 0

  // --- Les gestes sur un message ---

  // Montré tout de suite, confirmé ensuite, remis comme avant si c'est refusé.
  private async act(id: number, change: Partial<Message>, send: () => Promise<Message | void>): Promise<boolean> {
    const before = this.messages.get(id)
    if (!before) return false
    this.put([{ ...before, ...change }])
    this.changed()
    try {
      const saved = await send()
      if (saved) this.put([saved])
      this.changed()
      return true
    } catch (error) {
      this.put([before])
      this.fail(error)
      return false
    }
  }

  react = (id: number, emoji: string, only?: 'add') => {
    const message = this.messages.get(id)
    if (!message || isPending(id)) return
    const mine = message.reacts.find((reaction) => reaction.emoji === emoji)?.who.includes(this.me)
    if (mine && only === 'add') return
    const reacts = message.reacts.some((reaction) => reaction.emoji === emoji)
      ? message.reacts.map((reaction) => (reaction.emoji === emoji ? { emoji, who: mine ? reaction.who.filter((who) => who !== this.me) : [...reaction.who, this.me] } : reaction)).filter((reaction) => reaction.who.length)
      : [...message.reacts, { emoji, who: [this.me] }]
    void this.act(id, { reacts }, () => api.react(id, emoji))
  }

  keep = (id: number, silent = false) => {
    const message = this.messages.get(id)
    if (!message || isPending(id)) return
    const kept = !message.kept
    this.savedCount += kept ? 1 : -1
    if (this.savedList) this.savedList = kept ? [id, ...this.savedList.filter((other) => other !== id)] : this.savedList.filter((other) => other !== id)
    if (!silent) this.say(kept ? 'Mis de côté' : 'Tu ne gardes plus ce message', kept ? undefined : () => this.keep(id, true))
    void this.act(id, { kept }, () => api.keep(id, kept))
  }

  startEdit = (id: number | null) => {
    this.go({ edit: id })
    this.changed()
  }
  editLast = (ids: number[]): boolean => {
    const last = ids.filter((id) => id > 0 && this.messages.get(id)?.by === this.me && !this.messages.get(id)?.deleted).pop()
    if (last) this.startEdit(last)
    return last !== undefined
  }
  saveEdit = (id: number, html: string) => {
    this.go({ edit: null })
    const message = this.messages.get(id)
    if (!message || html === message.html) return this.changed()
    void this.act(id, { html, edited: true, text: plain(html) }, () => api.edit(id, html))
  }
  remove = async (id: number) => {
    if (await this.act(id, { deleted: true, html: '', text: '', files: [], reacts: [] }, () => api.remove(id))) {
      this.say('Message supprimé', () => void api.restore(id).then((saved) => (this.put([saved]), this.changed()), this.fail))
    }
  }
  unread = async (id: number) => {
    const message = this.messages.get(id)
    const conv = message && this.convs.get(message.convId)
    if (!conv) return
    const count = (this.rooms.get(conv.id)?.ids ?? []).filter((other) => other >= id && this.messages.get(other)?.by !== this.me).length
    this.convs.set(conv.id, { ...conv, lastRead: id - 1, unread: count, hot: conv.kind === 'ping' ? count : conv.hot })
    if (this.cols === 1) this.go({ pane: 'list' })
    this.go({ side: null })
    this.say('Marqué comme non lu')
    await api.unread(id).catch(this.fail)
  }
  copy = (id: number) =>
    void Promise.resolve(navigator.clipboard?.writeText(this.messages.get(id)?.text ?? '')).then(
      () => this.say('Texte copié'),
      () => this.say('Ton navigateur a refusé la copie'),
    )

  // --- Les réglages d'une conversation ---

  favorite = (conv: Conversation) => {
    this.setting(conv, { favorite: !conv.favorite })
    this.say(conv.favorite ? 'Retiré des favoris' : 'Ajouté en haut de ta liste')
  }
  setNotify = (conv: Conversation, notify: Notify) => this.setting(conv, { notify })
  private setting(conv: Conversation, change: { favorite?: boolean; notify?: Notify }) {
    this.convs.set(conv.id, { ...conv, ...change })
    this.changed()
    api.settings(conv.id, change).catch((error) => {
      this.convs.set(conv.id, conv)
      this.fail(error)
    })
  }
  saveChannel = async (input: ChannelInput, conv?: Conversation): Promise<boolean> => {
    try {
      const { id, conversations } = await api.saveChannel(input, conv?.id)
      this.setConvs(conversations)
      if (conv) this.say('Canal modifié')
      else this.openConv(id)
      return true
    } catch (error) {
      this.fail(error)
      return false
    }
  }

  // --- Le reste de l'écran ---

  setQuery = (query: string) => {
    this.query = query
    this.changed()
  }
  fold = (key: string) => {
    this.shut = { ...this.shut, [key]: !this.shut[key] }
    this.remember({ shut: this.shut })
    this.changed()
  }
  show = (modal: Modal | null) => {
    this.modal = modal
    this.pop = null
    this.changed()
  }
  openPop = (pop: Pop | null) => {
    if (pop === this.pop) return
    this.pop = pop
    this.changed()
  }
  // À côté du bouton sur ordinateur, dans une feuille au téléphone.
  chooseEmoji = (anchor: HTMLElement, done: (emoji: string) => void, message?: number) => {
    if (this.phone) this.show({ kind: 'emoji', done })
    else this.openPop({ kind: 'emoji', anchor, done, message })
  }
  say = (text: string, undo?: () => void) => {
    this.note = { text, undo, n: (this.note?.n ?? 0) + 1 }
    this.changed()
  }
  hush = () => {
    if (!this.note) return
    this.note = null
    this.changed()
  }
  private fail = (error: unknown) => this.say(error instanceof Error ? error.message : 'Ça n’a pas marché, réessaie.')
  private quietly(promise: Promise<unknown>) {
    // Une lecture perdue se refera à la prochaine ouverture.
    promise.catch(() => {})
  }
}

const typingKey = (conv: number, thread: number | null) => (thread ? `t${thread}` : `c${conv}`)
const toastKey = (message: Message) => (message.parentId && !message.also ? `t${message.parentId}` : `c${message.convId}`)

export const store = new Store()

export function useStore(from: Store = store): Store {
  useSyncExternalStore(from.subscribe, from.snapshot, from.snapshot)
  return from
}
