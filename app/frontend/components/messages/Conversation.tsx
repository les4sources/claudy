import { useRef } from 'react'

import { Icon } from '../ui'
import { Composer } from './Composer'
import { dayName, midnight, plural } from './format'
import { MessageRow } from './MessageRow'
import { ConvIcon, rolesOf, Tool, Void } from './parts'
import { store, useStore } from './store'
import type { Conversation as Conv, Message } from './types'
import { useLog } from './useLog'
import { ViewBody } from './Views'

// Au milieu : une conversation, ou les vues Fils et Mis de côté.
export function Main() {
  const { nav, convs } = useStore()
  const conv = nav.conv === null ? undefined : convs.get(nav.conv)
  return (
    <div className="mg-main" data-drop={conv && !nav.view ? `c${conv.id}` : undefined}>
      {nav.view ? (
        <>
          <header>
            <Back label="Retour aux conversations" onClick={store.toList} />
            <h2>{nav.view === 'saved' ? 'Mis de côté' : 'Fils'}</h2>
            <WindowTools />
          </header>
          <ViewBody key={nav.view} view={nav.view} />
        </>
      ) : conv ? (
        <Room key={conv.id} conv={conv} />
      ) : (
        <div className="mg-body" style={{ display: 'grid' }}>
          <Void title="Choisis une conversation">
            <p>Ou écris à quelqu’un avec le crayon.</p>
          </Void>
        </div>
      )}
    </div>
  )
}

export function Back({ label, onClick }: { label: string; onClick: () => void }) {
  return store.cols > 1 ? null : <Tool icon="left" label={label} className="mg-back" onClick={onClick} />
}

// Agrandir et ranger, tant qu'il n'y a qu'une colonne : à plusieurs, ces
// boutons sont en tête de la liste.
export function WindowTools() {
  if (store.cols > 1 || store.phone) return null
  return (
    <>
      <Tool icon="expand" label="Agrandir" onClick={() => store.resize(window.innerWidth)} />
      <Tool icon="down" label="Ranger la messagerie" onClick={store.close} />
    </>
  )
}

export const accessOf = (conv: Conv) => (conv.kind === 'channel' ? store.roleLabels(conv.roles) : 'Canal privé')

const subtitle = (conv: Conv) => {
  if (conv.kind !== 'ping') return `${accessOf(conv)}, ${plural(conv.people.length, 'personne')}`
  const others = store.others(conv)
  return others.length === 1 ? rolesOf(others[0]) : plural(conv.people.length, 'personne')
}

function Room({ conv }: { conv: Conv }) {
  const { rooms, messages, people, nav, pop, flash, jump, lines } = useStore()
  const body = useRef<HTMLDivElement>(null)
  const room = rooms.get(conv.id)
  const ids = room?.loaded ? room.ids : (room?.ids.filter((id) => id < 0) ?? [])
  const { onScroll, toEnd, far, seen, stuck } = useLog(body, jump, ids, `${conv.id}${room?.loaded ? '' : '…'}`, () => void store.loadOlder(conv.id))
  const title = store.title(conv)
  const line = lines.get(conv.id)
  const below = stuck ? 0 : ids.filter((id) => id > seen && messages.get(id)?.by !== store.me).length
  const typist = store.typist(conv.id)

  let past: Message | undefined
  const rows = ids.flatMap((id) => {
    const message = messages.get(id)
    if (!message) return []
    const day = !past || midnight(past.at) !== midnight(message.at)
    const fresh = line === id
    const follows = !day && !fresh && !!past && past.by === message.by && message.at - past.at < 3e5 && !past.replies && !past.deleted && !message.also && !message.kept
    past = message
    return [
      day && (
        <div key={`d${id}`} className="mg-sep">
          {dayName(message.at)}
        </div>
      ),
      fresh && (
        <div key="new" className="mg-sep mg-nv" data-new>
          Nouveau
        </div>
      ),
      <MessageRow key={message.key ?? id} message={message} mode="room" follows={follows} editing={nav.edit === id && !(nav.side?.kind === 'thread' && message.also)} active={pop?.message === id} flash={flash?.id === id ? flash.n : 0} people={people} />,
    ]
  })

  return (
    <>
      <header>
        <Back label="Retour aux conversations" onClick={store.toList} />
        <button type="button" className="mg-ttl" aria-label={`${title}, voir les détails`} onClick={store.toggleInfo}>
          <span style={{ display: 'grid', placeItems: 'center', width: 26, flex: 'none' }}>
            <ConvIcon conv={conv} />
          </span>
          <span>
            <b className="mg-cut">{title}</b>
            <small className="mg-cut">{subtitle(conv)}</small>
          </span>
        </button>
        <Tool icon="star" label={conv.favorite ? 'Retirer des favoris' : 'Ajouter aux favoris'} pressed={conv.favorite} onClick={() => store.favorite(conv)} />
        <WindowTools />
      </header>
      <div ref={body} className="mg-body" role="log" aria-label={`Messages, ${title}`} tabIndex={-1} onScroll={onScroll}>
        <div>
          {room?.loaded && !room.more && <Hello conv={conv} title={title} empty={ids.length === 0} />}
          {!room?.loaded && (
            <p className="mg-void">
              {room?.failed ? (
                <button type="button" className="mg-btn" onClick={() => store.openConv(conv.id)}>
                  Réessayer
                </button>
              ) : (
                'Je cherche les messages…'
              )}
            </p>
          )}
          {rows}
        </div>
      </div>
      <div className="mg-typ" aria-live="polite">
        {typist && `${typist} écrit…`}
      </div>
      <div className="mg-slot">
        {(far || below > 0) && (
          <button type="button" className="mg-down" onClick={toEnd}>
            <Icon name="down" size={17} />
            {below ? `${below} ${below > 1 ? 'nouveaux messages' : 'nouveau message'}` : 'Derniers messages'}
          </button>
        )}
        <Composer id={`c${conv.id}`} label={conv.kind === 'ping' ? `Écrire à ${title}` : `Écrire dans ${title}`} conv={conv} onUp={() => store.editLast(ids)} />
      </div>
    </>
  )
}

function Hello({ conv, title, empty }: { conv: Conv; title: string; empty: boolean }) {
  return (
    <div className="mg-hello">
      <h3>{conv.kind === 'ping' ? `Toi et ${title}` : title}</h3>
      <p>
        {conv.kind === 'ping'
          ? 'Personne d’autre ne lit cette conversation.'
          : `${conv.about ?? ''} ${conv.kind === 'private' ? 'Seules les personnes invitées voient ce canal.' : `Ouvert aux rôles : ${accessOf(conv)}.`}`}
      </p>
      {conv.kind !== 'ping' && empty && (
        <button type="button" className="mg-btn" onClick={store.toggleInfo}>
          Voir qui y a accès
        </button>
      )}
    </div>
  )
}
