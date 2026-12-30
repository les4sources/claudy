import { Icon } from '../ui'
import { plural } from './format'
import { MessageRow } from './MessageRow'
import { ConvIcon, Void } from './parts'
import { store, useStore } from './store'
import type { Message } from './types'

// Fils et Mis de côté : des messages cités, avec de quoi y retourner.
export function ViewBody({ view }: { view: 'threads' | 'saved' }) {
  const { threadCards, savedList, messages, people } = useStore()
  const row = (message: Message) => <MessageRow key={message.id} message={message} mode="quiet" people={people} />
  const head = (message: Message, unread = 0) => {
    const conv = store.convs.get(message.convId)
    return (
      <div className="mg-hd">
        {conv && <ConvIcon conv={conv} />}
        <b className="mg-cut">{conv && store.title(conv)}</b>
        {unread > 0 && <span className="mg-n">{unread}</span>}
      </div>
    )
  }

  if (view === 'saved') {
    const kept = savedList?.flatMap((id) => messages.get(id) ?? [])
    if (!kept) return <Loading />
    if (kept.length === 0) {
      return (
        <Empty title="Rien de côté">Garde un message avec le signet : un code, une adresse, une consigne. Tu le retrouveras ici.</Empty>
      )
    }
    return (
      <div className="mg-body">
        <p className="mg-lead">Ce que tu veux retrouver. Toi seul·e vois cette liste.</p>
        {kept.map((message) => (
          <section key={message.id} className="mg-tc">
            {head(message)}
            {row(message)}
            <div className="mg-ft">
              <button type="button" className="mg-btn" onClick={() => void store.goTo(message)}>
                Voir dans la conversation
              </button>
              <button type="button" className="mg-btn" onClick={() => store.keep(message.id)}>
                Ne plus garder
              </button>
            </div>
          </section>
        ))}
      </div>
    )
  }

  if (!threadCards) return <Loading />
  if (threadCards.length === 0) return <Empty title="Pas encore de fil">Réponds dans un fil pour garder un sujet à part, sans remplir le canal.</Empty>
  return (
    <div className="mg-body">
      <p className="mg-lead">Les fils que tu as ouverts, où tu as répondu, ou où l’on te mentionne.</p>
      {threadCards.map((card) => {
        const root = messages.get(card.root.id) ?? card.root
        const more = root.replies - card.tail.length
        return (
          <section key={root.id} className="mg-tc">
            {head(root, root.threadUnread)}
            {row(root)}
            {more > 0 && <div className="mg-cnt">{more > 1 ? `${more} autres réponses` : '1 autre réponse'}</div>}
            {card.tail.map((reply) => row(messages.get(reply.id) ?? reply))}
            <div className="mg-ft">
              <button type="button" className="mg-btn" aria-label={`Répondre, ${plural(root.replies, 'réponse')}`} onClick={() => store.openThread(root.id)}>
                <Icon name="reply" size={17} />
                Répondre
              </button>
            </div>
          </section>
        )
      })}
    </div>
  )
}

const Loading = () => <p className="mg-load">Un instant…</p>

const Empty = ({ title, children }: { title: string; children: string }) => (
  <div className="mg-body" style={{ display: 'grid' }}>
    <Void title={title}>
      <p>{children}</p>
    </Void>
  </div>
)
