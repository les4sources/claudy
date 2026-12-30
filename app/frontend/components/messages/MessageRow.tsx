import { router } from '@inertiajs/react'
import { memo, useEffect, useRef, type MouseEvent } from 'react'

import { Icon } from '../ui'
import { Composer } from './Composer'
import { QUICK } from './emoji'
import { daysAgo, fileSize, hm, lone, plural, rich, when } from './format'
import { Face } from './parts'
import { isPending, store } from './store'
import type { Message, Person } from './types'

// Un message. `mode` : dans la conversation, dans un fil, ou simplement cité
// (Fils, Mis de côté), sans ses gestes. `follows` : même personne, juste après.
type Props = {
  message: Message
  mode: 'room' | 'thread' | 'quiet'
  follows?: boolean
  editing?: boolean
  active?: boolean
  flash?: number
  // Ne sert qu'à redessiner quand une photo ou un nom a changé.
  people: Map<number, Person>
}

export const MessageRow = memo(function MessageRow({ message, mode, follows = false, editing = false, active = false, flash = 0 }: Props) {
  const row = useRef<HTMLElement>(null)
  const quiet = mode === 'quiet'
  const author = store.person(message.by)
  const kept = message.kept && !quiet
  const pending = isPending(message.id)

  useEffect(() => {
    if (!flash || !row.current) return
    const element = row.current
    element.classList.remove('mg-flash')
    void element.offsetWidth
    element.classList.add('mg-flash')
  }, [flash])
  useEffect(() => {
    if (editing) row.current?.scrollIntoView({ block: 'nearest' })
  }, [editing])

  const classes = ['mg-msg', follows && 'mg-co', kept && 'mg-kept', active && 'mg-act', message.state === 'sending' && message.files.length > 0 && 'mg-wait'].filter(Boolean).join(' ')
  return (
    <article ref={row} className={classes} data-msg={quiet || pending || message.deleted ? undefined : message.id} data-id={message.id} data-thread={mode === 'thread' || undefined} tabIndex={quiet ? undefined : 0} aria-label={`${author.name}, ${when(message.at)}`}>
      {kept && (
        <span className="mg-keep">
          <Icon name="bookmark" size={14} />
          Mis de côté
        </span>
      )}
      {follows ? <time>{hm(message.at)}</time> : <Face person={author} />}
      <div className="mg-ct">
        {!follows && (
          <div className="mg-who">
            <b>{author.name}</b>
            <time>{daysAgo(message.at) > 0 && mode !== 'room' ? when(message.at) : hm(message.at)}</time>
          </div>
        )}
        {message.also && mode === 'room' && <div className="mg-ed-t">A répondu dans un fil et ici</div>}
        {message.deleted ? (
          <div className="mg-tx mg-gone">Message supprimé</div>
        ) : editing ? (
          <Composer key={message.id} id={`e${message.id}`} label="Modifier le message" editing={message} />
        ) : (
          message.html && <div className={`mg-tx${lone(message.html) ? ' mg-big' : ''}`} onClick={follow} dangerouslySetInnerHTML={{ __html: rich(message.html, store.me, message.edited) }} />
        )}
        <Files message={message} />
        {!quiet && <Reactions message={message} />}
        {message.state === 'failed' && (
          <div className="mg-fail" role="alert">
            Pas envoyé.
            <button type="button" onClick={() => store.retry(message.id)}>
              Réessayer
            </button>
            <button type="button" onClick={() => store.discard(message.id)}>
              Abandonner
            </button>
          </div>
        )}
        {mode === 'room' && message.replies > 0 && <Replies message={message} />}
      </div>
      {!quiet && !pending && !editing && !message.deleted && <Tools message={message} mode={mode} />}
    </article>
  )
})

// Un lien vers Claudy s'ouvre dans l'app, sans nouvel onglet.
function follow(event: MouseEvent) {
  const link = (event.target as HTMLElement).closest('a')
  if (!link || event.metaKey || event.ctrlKey || event.shiftKey) return
  const url = new URL(link.href)
  if (url.origin !== window.location.origin || /^\/(rails|messagerie)\//.test(url.pathname)) return
  event.preventDefault()
  if (store.phone || store.nav.size === 'wide') store.close()
  router.visit(url.pathname + url.search + url.hash)
}

function Files({ message }: { message: Message }) {
  if (message.files.length === 0) return null
  const pictures = message.files.filter((file) => file.kind === 'image').length
  return (
    <div className="mg-fs">
      {message.files.map((file, index) => {
        const open = { type: 'button' as const, 'aria-label': `Ouvrir ${file.name}`, onClick: () => store.show({ kind: 'look', message, index }) }
        if (file.kind === 'image') {
          return (
            <button key={file.id} {...open} className={`mg-f${Math.min(pictures, 3)}`}>
              <img src={file.preview ?? file.src} alt={file.name} loading="lazy" />
            </button>
          )
        }
        if (file.kind === 'video') {
          return (
            <button key={file.id} {...open} className="mg-vid">
              {file.preview ? <img src={file.preview} alt="" loading="lazy" /> : <video src={`${file.src}#t=0.1`} preload="metadata" muted playsInline />}
              <span className="mg-ply">
                <Icon name="play" size={24} />
              </span>
            </button>
          )
        }
        return (
          <button key={file.id} {...open} className="mg-doc">
            {file.preview && (
              <span className="mg-pg">
                <img src={file.preview} alt="" loading="lazy" />
              </span>
            )}
            <span className="mg-nm">
              <Icon name="file" size={24} />
              <span>
                <b className="mg-cut">{file.name}</b>
                <small>
                  {file.kind === 'pdf' ? 'PDF, ' : ''}
                  {fileSize(file.size)}
                </small>
              </span>
            </span>
          </button>
        )
      })}
    </div>
  )
}

function Reactions({ message }: { message: Message }) {
  if (message.reacts.length === 0) return null
  return (
    <div className="mg-rx">
      {message.reacts.map(({ emoji, who }) => {
        const names = who.map((id) => (id === store.me ? 'toi' : store.person(id).name)).join(', ')
        return (
          <button key={emoji} type="button" aria-pressed={who.includes(store.me)} title={names} aria-label={`${emoji} ${names}`} onClick={() => store.react(message.id, emoji)}>
            <span>{emoji}</span>
            {who.length}
          </button>
        )
      })}
      <button type="button" aria-label="Ajouter une réaction" onClick={(event) => store.chooseEmoji(event.currentTarget, (emoji) => store.react(message.id, emoji, 'add'), message.id)}>
        <Icon name="react" size={17} />
      </button>
    </div>
  )
}

function Replies({ message }: { message: Message }) {
  const last = message.lastReplyAt ?? message.at
  return (
    <button type="button" className="mg-rp" onClick={() => store.openThread(message.id)}>
      <span className="mg-avs">
        {message.replyPeople.map((id) => (
          <Face key={id} person={store.person(id)} small />
        ))}
      </span>
      <b>{plural(message.replies, 'réponse')}</b>
      {message.threadUnread > 0 && (
        <>
          <span className="mg-dot" />
          <span className="ui-sr">nouvelle</span>
        </>
      )}
      <span className="mg-cut">Dernière {daysAgo(last) > 0 ? when(last) : `à ${hm(last)}`}</span>
    </button>
  )
}

function Tools({ message, mode }: { message: Message; mode: Props['mode'] }) {
  const { id, kept } = message
  return (
    <div className="mg-tools" role="group" aria-label="Gestes">
      {QUICK.map((emoji) => (
        <button key={emoji} type="button" className="mg-q" aria-label={`Réagir ${emoji}`} onClick={() => store.react(id, emoji)}>
          {emoji}
        </button>
      ))}
      <button type="button" title="Réagir" aria-label="Réagir" onClick={(event) => store.chooseEmoji(event.currentTarget, (emoji) => store.react(id, emoji, 'add'), id)}>
        <Icon name="react" size={18} />
      </button>
      {mode === 'room' && (
        <button type="button" title="Répondre dans un fil" aria-label="Répondre dans un fil" onClick={() => store.openThread(id)}>
          <Icon name="thread" size={18} />
        </button>
      )}
      <button type="button" className={kept ? 'mg-on' : undefined} title={kept ? 'Ne plus garder' : 'Mettre de côté'} aria-label={kept ? 'Ne plus garder' : 'Mettre de côté'} onClick={() => store.keep(id)}>
        <Icon name="bookmark" size={18} />
      </button>
      <button type="button" title="Autres gestes" aria-label="Autres gestes" onClick={(event) => store.openPop({ kind: 'menu', anchor: event.currentTarget, message: id })}>
        <Icon name="dots" size={18} />
      </button>
    </div>
  )
}
