import { useId, useState } from 'react'

import { textToHtml } from '../../utils/text_to_html'
import { Avatar, type AvatarPerson } from './Avatar'
import { Button } from './Button'
import { RichTextView } from './RichText'

export type Comment = { id: number | string; author: AvatarPerson; at: string; html: string; mine?: boolean }

// Un FIL DE DISCUSSION sous une fiche (projet, action, séjour) : les
// messages du plus ancien au plus récent, puis la zone pour écrire.
// `onSend` reçoit le message en HTML, retours à la ligne compris, prêt à
// enregistrer (Action Text) ; il rend une promesse (la visite Inertia) pour
// que le bouton reste désactivé pendant l'envoi.
// Remplace `Comments::ThreadComponent` (`ui-thread`).
export function Thread({
  comments,
  onSend,
  title = 'Discussion',
  placeholder = 'Écris un message…',
}: {
  comments: Comment[]
  onSend?: (html: string) => Promise<unknown> | void
  title?: string
  placeholder?: string
}) {
  const id = useId()
  const [body, setBody] = useState('')
  const [busy, setBusy] = useState(false)

  const send = async () => {
    if (!onSend || !body.trim()) return
    setBusy(true)
    try {
      await onSend(textToHtml(body))
      setBody('')
    } finally {
      setBusy(false)
    }
  }

  return (
    <section className="ui-thr" aria-labelledby={id}>
      <h2 className="ui-h3" id={id}>
        {title}
        <span className="ui-tab-n">{comments.length}</span>
      </h2>
      {comments.length === 0 ? (
        <p className="ui-empty">Personne n’a encore écrit ici.</p>
      ) : (
        <ol className="ui-thr-l">
          {comments.map((comment) => (
            <li key={comment.id} className={`ui-thr-c${comment.mine ? ' is-mine' : ''}`}>
              <Avatar person={comment.author} small />
              <div className="ui-thr-m">
                <p className="ui-thr-h">
                  <b>{comment.author.name}</b>
                  <span className="ui-muted">{comment.at}</span>
                </p>
                <RichTextView html={comment.html} />
              </div>
            </li>
          ))}
        </ol>
      )}
      {onSend && (
        <form
          className="ui-thr-f"
          onSubmit={(event) => {
            event.preventDefault()
            void send()
          }}
        >
          <label className="ui-sr" htmlFor={`${id}-body`}>
            Ton message
          </label>
          <textarea
            id={`${id}-body`}
            className="ui-input ui-textarea"
            rows={3}
            placeholder={placeholder}
            value={body}
            onChange={(event) => setBody(event.target.value)}
            onKeyDown={(event) => {
              if (event.key === 'Enter' && (event.metaKey || event.ctrlKey)) void send()
            }}
          />
          <div className="ui-thr-act">
            <span className="ui-hint">⌘ + Entrée pour envoyer</span>
            <Button type="submit" small variant="primary" loading={busy} disabled={!busy && !body.trim()}>
              Envoyer
            </Button>
          </div>
        </form>
      )}
    </section>
  )
}
