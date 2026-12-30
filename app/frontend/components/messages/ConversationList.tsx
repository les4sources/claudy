import { useEffect, useRef, useState, type ReactNode } from 'react'

import { Icon } from '../ui'
import { api } from './api'
import { fold, when } from './format'
import { ConvIcon, Face, Tool } from './parts'
import { store, useStore } from './store'
import type { Conversation, Message } from './types'

// À gauche : les fils, les messages mis de côté, les favoris, les canaux et les
// pings. « Trouver… » cherche aussi les personnes et les messages.
export function ConversationList() {
  const { nav, query, phone, cols, convs, threadsUnread, savedCount } = useStore()
  const list = useRef<HTMLElement>(null)
  const field = useRef<HTMLInputElement>(null)
  useEffect(() => {
    if (!store.phone && nav.conv === null) field.current?.focus()
    // Seulement à l'ouverture.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])
  const all = [...convs.values()]
  const channels = all.filter((conv) => !conv.favorite && conv.kind !== 'ping').sort((a, b) => (a.name ?? '').localeCompare(b.name ?? '', 'fr'))
  const pings = all.filter((conv) => !conv.favorite && conv.kind === 'ping').sort((a, b) => b.lastAt - a.lastAt)
  const favorites = all.filter((conv) => conv.favorite)
  const current = (view: string) => (nav.view === view && cols > 1 ? 'true' : undefined)

  return (
    <div className="mg-list">
      <header>
        <h2>Messages</h2>
        <Tool icon="pencil" label="Nouveau message" onClick={() => store.show({ kind: 'ping' })} />
        {phone ? (
          <Tool icon="x" label="Revenir à Claudy" onClick={store.close} />
        ) : (
          <>
            <Tool icon={nav.size === 'wide' ? 'shrink' : 'expand'} label={nav.size === 'wide' ? 'Réduire' : 'Agrandir'} onClick={() => store.resize(window.innerWidth)} />
            <Tool icon="down" label="Ranger la messagerie" onClick={store.close} />
          </>
        )}
      </header>
      <div className="mg-find">
        <Icon name="search" size={18} />
        <input
          ref={field}
          className="mg-fld"
          type="search"
          aria-label="Trouver une conversation, une personne, un message"
          placeholder="Trouver…"
          autoComplete="off"
          value={query}
          onChange={(event) => store.setQuery(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === 'Enter' && query.trim()) list.current?.querySelector<HTMLElement>('.mg-it')?.click()
            if (event.key !== 'Escape' || !query) return
            event.preventDefault()
            event.stopPropagation()
            store.setQuery('')
          }}
        />
      </div>
      <nav ref={list} className="mg-scroll" aria-label="Conversations">
        {query.trim() ? (
          <Results query={query.trim()} all={all} />
        ) : (
          <>
            <button type="button" className={`mg-it${threadsUnread ? ' mg-new' : ''}`} aria-current={current('threads')} onClick={() => store.openView('threads')}>
              <i>
                <Icon name="thread" size={18} />
              </i>
              <span className="mg-cut">Fils</span>
              {threadsUnread > 0 && <span className="mg-n">{threadsUnread}</span>}
            </button>
            <button type="button" className="mg-it" aria-current={current('saved')} onClick={() => store.openView('saved')}>
              <i>
                <Icon name="bookmark" size={18} />
              </i>
              <span className="mg-cut">Mis de côté</span>
              <small>{savedCount || ''}</small>
            </button>
            {favorites.length > 0 && <Section id="fav" name="Favoris" rows={favorites} />}
            <Section id="canaux" name="Canaux" rows={channels} add={<Tool icon="plus" label="Créer un canal" onClick={() => store.show({ kind: 'channel' })} />} />
            <Section id="pings" name="Pings" rows={pings} add={<Tool icon="plus" label="Écrire à quelqu’un" onClick={() => store.show({ kind: 'ping' })} />} />
          </>
        )}
      </nav>
    </div>
  )
}

// Repliée, une section montre encore ce qui est à lire.
function Section({ id, name, rows, add }: { id: string; name: string; rows: Conversation[]; add?: ReactNode }) {
  const shut = store.shut[id] ?? false
  return (
    <>
      <div className="mg-sec">
        <button type="button" aria-expanded={!shut} onClick={() => store.fold(id)}>
          <Icon name="down" size={15} />
          {name}
        </button>
        {add}
      </div>
      {(shut ? rows.filter((conv) => conv.unread > 0) : rows).map((conv) => (
        <Row key={conv.id} conv={conv} />
      ))}
    </>
  )
}

function Row({ conv }: { conv: Conversation }) {
  const { nav, cols } = store
  const current = cols > 1 && !nav.view && nav.conv === conv.id
  const quiet = conv.notify === 'none'
  const fresh = !quiet && conv.unread > 0
  return (
    <button type="button" className={`mg-it${fresh || conv.hot ? ' mg-new' : ''}${quiet ? ' mg-mute' : ''}`} aria-current={current || undefined} onClick={() => store.openConv(conv.id)}>
      <i>
        <ConvIcon conv={conv} />
      </i>
      <span className="mg-cut">{store.title(conv)}</span>
      {!current && store.hasDraft(`c${conv.id}`) && (
        <span title="Brouillon">
          <Icon name="pencil" size={15} />
          <span className="ui-sr">brouillon</span>
        </span>
      )}
      {quiet && <Icon name="belloff" size={15} />}
      {conv.hot > 0 ? (
        <span className="mg-n">
          {conv.hot}
          <span className="ui-sr"> à lire</span>
        </span>
      ) : (
        fresh && (
          <>
            <span className="mg-dot" />
            <span className="ui-sr">nouveau</span>
          </>
        )
      )}
    </button>
  )
}

function Results({ query, all }: { query: string; all: Conversation[] }) {
  const [found, setFound] = useState<{ query: string; messages: Message[] } | null>(null)
  useEffect(() => {
    let stale = false
    const timer = window.setTimeout(() => {
      api.search(query).then(
        ({ messages }) => !stale && setFound({ query, messages }),
        () => !stale && setFound({ query, messages: [] }),
      )
    }, 220)
    return () => {
      stale = true
      window.clearTimeout(timer)
    }
  }, [query])

  const wanted = fold(query)
  const convs = all.filter((conv) => fold(store.title(conv)).includes(wanted))
  const met = new Set(convs.filter((conv) => conv.kind === 'ping' && conv.people.length === 2).flatMap((conv) => conv.people))
  const people = [...store.people.values()].filter((person) => person.active && person.id !== store.me && !met.has(person.id) && fold(person.name).includes(wanted))
  const messages = found?.messages ?? []
  if (!convs.length && !people.length && !messages.length) return <p className="mg-void">{found?.query === query ? `Rien pour « ${query} ».` : 'Je cherche…'}</p>
  return (
    <>
      {convs.length > 0 && <Heading>Conversations</Heading>}
      {convs.map((conv) => (
        <button key={conv.id} type="button" className="mg-it" onClick={() => store.openConv(conv.id)}>
          <i>
            <ConvIcon conv={conv} />
          </i>
          <span className="mg-cut">{marked(store.title(conv), wanted)}</span>
        </button>
      ))}
      {people.length > 0 && <Heading>Personnes</Heading>}
      {people.map((person) => (
        <button key={person.id} type="button" className="mg-it" onClick={() => void store.pingWith([person.id])}>
          <i>
            <Face person={person} small />
          </i>
          <span className="mg-cut">{marked(person.name, wanted)}</span>
        </button>
      ))}
      {messages.length > 0 && <Heading>Messages</Heading>}
      {messages.map((message) => {
        const conv = store.convs.get(message.convId)
        return (
          <button key={message.id} type="button" className="mg-it mg-res" onClick={() => void store.goTo(message)}>
            <i>
              <Face person={store.person(message.by)} small />
            </i>
            <span className="mg-cut">
              {marked(around([message.text, ...message.files.map((file) => file.name)].filter(Boolean).join(' '), wanted), wanted)}
              <small className="mg-cut">
                {conv && `${store.title(conv)}, `}
                {when(message.at)}
              </small>
            </span>
          </button>
        )
      })}
    </>
  )
}

const Heading = ({ children }: { children: string }) => (
  <div className="mg-sec">
    <button type="button" tabIndex={-1}>
      {children}
    </button>
  </div>
)

function marked(text: string, wanted: string): ReactNode {
  const at = fold(text).indexOf(wanted)
  // Une lettre qui change de longueur sans son accent décalerait la marque.
  if (at < 0 || fold(text).length !== text.length) return text
  return (
    <>
      {text.slice(0, at)}
      <mark>{text.slice(at, at + wanted.length)}</mark>
      {text.slice(at + wanted.length)}
    </>
  )
}

const around = (text: string, wanted: string) => {
  const at = fold(text).indexOf(wanted)
  return at > 26 ? `…${text.slice(at - 18)}` : text
}
