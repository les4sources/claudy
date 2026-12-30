import { useEffect, useRef, useState } from 'react'

import { Icon } from '../ui'
import { api } from './api'
import { Composer } from './Composer'
import { Back, WindowTools } from './Conversation'
import { plural } from './format'
import { MessageRow } from './MessageRow'
import { Face, rolesOf, Tool } from './parts'
import { store, useStore } from './store'
import type { Conversation, Message, Notify } from './types'
import { useLog } from './useLog'

// À droite : un fil, ou les détails de la conversation.
export function Side() {
  const { nav, convs, messages } = useStore()
  const { side } = nav
  if (!side) return <div className="mg-side" />
  if (side.kind === 'thread') {
    const root = messages.get(side.id)
    const conv = convs.get(root?.convId ?? nav.conv ?? 0)
    return (
      <div className="mg-side" data-drop={`t${side.id}`}>
        {conv && <Thread key={side.id} id={side.id} root={root} conv={conv} />}
      </div>
    )
  }
  const conv = nav.conv === null ? undefined : convs.get(nav.conv)
  return <div className="mg-side">{conv && <Info key={conv.id} conv={conv} />}</div>
}

const Close = () => (store.cols === 3 ? <Tool icon="x" label="Fermer" onClick={store.toConv} /> : <WindowTools />)
// À deux colonnes, le panneau prend la place de la conversation : il en faut
// revenir aussi.
const Return = () => (store.cols === 2 ? <Tool icon="left" label="Retour" className="mg-back" onClick={store.toConv} /> : <Back label="Retour" onClick={store.toConv} />)

function Thread({ id, root, conv }: { id: number; root: Message | undefined; conv: Conversation }) {
  const { threads, messages, people, nav, pop, flash, threadJump } = useStore()
  const body = useRef<HTMLDivElement>(null)
  const ids = threads.get(id)?.ids ?? []
  const { onScroll } = useLog(body, threadJump, ids, `t${id}`)
  const typist = store.typist(conv.id, id)
  const title = store.title(conv)
  const row = (message: Message, follows: boolean) => (
    <MessageRow key={message.key ?? message.id} message={message} mode="thread" follows={follows} editing={nav.edit === message.id} active={pop?.message === message.id} flash={flash?.id === message.id ? flash.n : 0} people={people} />
  )
  const replies = ids.flatMap((reply) => messages.get(reply) ?? [])
  return (
    <>
      <header>
        <Return />
        <div className="mg-ttl" style={{ background: 'none' }}>
          <span>
            <b>Fil</b>
            <small className="mg-cut">{title}</small>
          </span>
        </div>
        <Close />
      </header>
      <div ref={body} className="mg-body" role="log" aria-label="Messages du fil" tabIndex={-1} onScroll={onScroll}>
        <div>
          {root && row(root, false)}
          {replies.length > 0 && <div className="mg-cnt">{plural(replies.length, 'réponse')}</div>}
          {replies.map((reply, index) => {
            const past = replies[index - 1]
            return row(reply, !!past && past.by === reply.by && reply.at - past.at < 3e5 && !reply.kept)
          })}
        </div>
      </div>
      <div className="mg-typ" aria-live="polite">
        {typist && `${typist} écrit…`}
      </div>
      <div className="mg-slot">
        <Composer id={`t${id}`} label="Répondre…" conv={conv} thread={{ root: id, also: `Envoyer aussi dans ${conv.kind === 'ping' ? 'la conversation' : title}` }} onUp={() => store.editLast(ids)} />
      </div>
    </>
  )
}

const NOTIFY: [Notify, string][] = [
  ['all', 'De tout'],
  ['mentions', 'Si on me mentionne'],
  ['none', 'Jamais'],
]

function Info({ conv }: { conv: Conversation }) {
  const [withFiles, setWithFiles] = useState<Message[]>([])
  useEffect(() => {
    let stale = false
    api.files(conv.id).then(({ messages }) => !stale && setWithFiles(messages), () => {})
    return () => {
      stale = true
    }
  }, [conv.id, conv.lastAt])
  const files = withFiles.flatMap((message) => message.files.map((file, index) => ({ file, index, message })))
  return (
    <>
      <header>
        <Return />
        <h2 className="mg-cut">{conv.kind === 'ping' ? 'Détails' : conv.name}</h2>
        <Close />
      </header>
      <div className="mg-body">
        <div className="mg-inf">
          {conv.about && <p>{conv.about}</p>}
          <section>
            <h3 id="mg-notify">Me prévenir</h3>
            <div className="mg-chips" role="radiogroup" aria-labelledby="mg-notify">
              {NOTIFY.filter(([key]) => conv.kind !== 'ping' || key !== 'mentions').map(([key, label]) => (
                <button key={key} type="button" className="mg-chip" role="radio" aria-checked={conv.notify === key} onClick={() => store.setNotify(conv, key)}>
                  {label}
                </button>
              ))}
            </div>
          </section>
          {files.length > 0 && (
            <section>
              <h3>Fichiers</h3>
              <div className="mg-gal">
                {files.map(({ file, index, message }) => (
                  <button key={file.id} type="button" aria-label={`Ouvrir ${file.name}`} title={file.name} onClick={() => store.show({ kind: 'look', message, index })}>
                    {file.preview || file.kind === 'image' ? (
                      <img src={file.preview ?? file.src} alt="" loading="lazy" />
                    ) : (
                      file.kind !== 'video' && (
                        <span style={{ display: 'grid', placeItems: 'center', height: '100%' }}>
                          <Icon name="file" size={26} />
                        </span>
                      )
                    )}
                    {file.kind === 'video' && (
                      <span className="mg-ply">
                        <Icon name="play" size={14} />
                      </span>
                    )}
                  </button>
                ))}
              </div>
            </section>
          )}
          <section>
            <h3>{conv.kind === 'channel' ? 'Qui y a accès' : 'Dans cette conversation'}</h3>
            {conv.kind === 'channel' && (
              <div className="mg-chips" style={{ marginBottom: 8 }}>
                {store.roles
                  .filter((role) => conv.roles.includes(role.key))
                  .map((role) => (
                    <span key={role.key} className="mg-chip mg-st">
                      {role.group}
                    </span>
                  ))}
              </div>
            )}
            {store.members(conv).map((person) =>
              person.id === store.me || !person.active ? (
                <div key={person.id} className="mg-pp">
                  <Face person={person} />
                  <span>
                    <b>
                      {person.name}
                      {person.id === store.me && ' (toi)'}
                    </b>
                    <small>{rolesOf(person)}</small>
                  </span>
                </div>
              ) : (
                <button key={person.id} type="button" className="mg-pp" title={`Écrire à ${person.name}`} onClick={() => void store.pingWith([person.id])}>
                  <Face person={person} />
                  <span>
                    <b>{person.name}</b>
                    <small>{rolesOf(person)}</small>
                  </span>
                  <Icon name="chat" size={18} />
                </button>
              ),
            )}
          </section>
          {conv.kind !== 'ping' && (
            <div className="mg-chips">
              <button type="button" className="mg-btn" onClick={() => store.show({ kind: 'channel', conversation: conv })}>
                <Icon name="pencil" size={17} />
                Modifier le canal
              </button>
            </div>
          )}
        </div>
      </div>
    </>
  )
}
