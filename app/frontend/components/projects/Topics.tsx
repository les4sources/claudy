// Les discussions d'un projet. Une seule s'ouvre d'office ; plusieurs se
// choisissent dans une liste, la dernière où l'on a écrit en tête.
import { Link } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { CommentThread } from '../comments/CommentThread'
import { ActionButton, Avatar, Button, Confirm, Icon, Menu, Status, TextField } from '../ui'
import { NameDialog } from './NameDialog'
import type { Topic, TopicRow } from './types'
import { useSend } from './useSend'
import { authorName } from './words'

export function Topics({ topics, topic, listUrl }: { topics: TopicRow[]; topic: Topic | null; listUrl: string }) {
  if (topic) return <TopicView key={topic.id} topic={topic} count={topics.length} listUrl={listUrl} />
  if (topics.length === 0) return <p className="pj-none">Aucune discussion. Lance la première en bas de la page.</p>
  return (
    <section className="pj-sec" aria-label="Les discussions">
      <ul className="pj-list">
        {topics.map((row) => (
          <li key={row.id} className={row.unread > 0 ? 'is-new' : undefined}>
            <Link className="pj-row" href={row.url}>
              <Avatar person={row.who} />
              <span className="pj-row-m">
                <strong>{row.title}</strong>
                {row.excerpt && (
                  <span className="pj-cut">
                    {authorName(row.who)} : {row.excerpt}
                  </span>
                )}
              </span>
              {row.unread > 0 ? <span className="pj-new">{row.unread > 1 ? `${row.unread} nouveaux` : '1 nouveau'}</span> : row.decided && <Status kind="ok" label="Décidé" />}
              <span className="pj-when">{row.at}</span>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  )
}

function TopicView({ topic, count, listUrl }: { topic: Topic; count: number; listUrl: string }) {
  const [deciding, setDeciding] = useState(false)
  const [renaming, setRenaming] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const { busy, send } = useSend()

  return (
    <section className="pj-sec">
      {count > 1 && <Back href={listUrl} label={`Les ${count} discussions`} />}
      <div className="pj-title">
        <h2 className="pj-h2 pj-h2-l">{topic.title}</h2>
        <Menu
          label="Gestes sur la discussion"
          items={[
            { label: 'Renommer', icon: 'pencil', onSelect: () => setRenaming(true) },
            { label: 'Supprimer la discussion', icon: 'trash', danger: true, onSelect: () => setDeleting(true) },
          ]}
        />
      </div>
      {topic.task && (
        <p className="pj-when">
          Sur la tâche <Link href={topic.task.url}>{topic.task.name}</Link>
        </p>
      )}
      <CommentThread
        thread={topic.thread}
        title={null}
        placeholder="Répondre…"
        sendLabel="Répondre"
        messageActions={(comment) => (
          <button type="button" className="ui-card-link pj-totask" onClick={() => void send('post', topic.taskUrl, { comment_id: comment.id })}>
            En faire une tâche
          </button>
        )}
        sendActions={
          <>
            {!deciding && (
              <Button small icon="check" onClick={() => setDeciding(true)}>
                Noter ce qu’on décide
              </Button>
            )}
            {topic.nextGathering && !topic.agenda && (
              <ActionButton small icon="calendar" href={topic.agendaUrl}>
                En parler au prochain rassemblement
              </ActionButton>
            )}
          </>
        }
      >
        {topic.decisions.map((decision) => (
          <p key={decision.id} className="pj-decided">
            <Icon name="check" size={20} />
            <span>
              <strong>On a décidé :</strong> {decision.text} <Link href={decision.url}>Au registre</Link>
            </span>
          </p>
        ))}
        {topic.agenda && (
          <p className="pj-when">
            <Status kind="ok" label="À l’ordre du jour" /> <Link href={topic.agenda.url}>{topic.agenda.name}</Link>
          </p>
        )}
        {deciding && <DecisionForm url={topic.decisionUrl} onClose={() => setDeciding(false)} />}
      </CommentThread>
      <NameDialog open={renaming} title="Renommer la discussion" initial={topic.title} submitLabel="Renommer" onClose={() => setRenaming(false)} visit={(title) => ['patch', topic.url, { topic: { title } }]} />
      <Confirm open={deleting} title={`Supprimer « ${topic.title} » ?`} confirmLabel="Supprimer la discussion" danger busy={busy} onConfirm={() => void send('delete', topic.url)} onCancel={() => setDeleting(false)}>
        Ses messages partent avec elle. Les décisions notées restent au registre.
      </Confirm>
    </section>
  )
}

function DecisionForm({ url, onClose }: { url: string; onClose: () => void }) {
  const [text, setText] = useState('')
  const { busy, send } = useSend()
  const submit = async (event: FormEvent) => {
    event.preventDefault()
    if (text.trim() && (await send('post', url, { decision: { text } }))) onClose()
  }
  return (
    <form className="pj-inl" onSubmit={submit}>
      <TextField label="Qu’avez-vous décidé ?" autoComplete="off" autoFocus value={text} onChange={(event) => setText(event.target.value)} />
      <div className="pj-acts">
        <Button type="submit" small variant="primary" loading={busy} disabled={!busy && !text.trim()}>
          Noter la décision
        </Button>
        <Button small onClick={onClose}>
          Annuler
        </Button>
      </div>
    </form>
  )
}

export function Back({ href, label }: { href: string; label: string }) {
  return (
    <Link className="pj-lnk" href={href}>
      <Icon name="left" size={16} />
      {label}
    </Link>
  )
}
