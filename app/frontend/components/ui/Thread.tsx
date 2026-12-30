import { useId, useState, type ReactNode } from 'react'

import { textToHtml } from '../../utils/text_to_html'
import { Avatar, type AvatarPerson } from './Avatar'
import { Button } from './Button'
import { Confirm } from './Dialog'
import { RichTextEditor, RichTextView } from './RichText'

export type Comment = {
  id: number | string
  author: AvatarPerson
  at: string
  html: string
  mine?: boolean
  // La personne connectée peut le corriger ou le retirer.
  editable?: boolean
}

export type EditorUrls = { directUploadUrl: string; blobUrlTemplate: string }

// Un FIL DE DISCUSSION sous une fiche (projet, action, séjour) : les
// messages du plus ancien au plus récent, puis la zone pour écrire.
// `onSend` reçoit le message en HTML, retours à la ligne compris, prêt à
// enregistrer (Action Text) ; il rend une promesse (la visite Inertia) pour
// que le bouton reste désactivé pendant l'envoi. `onEdit` et `onDelete` posent
// « Modifier » et « Supprimer » sous les messages `editable` ; `editor` dit à
// l'éditeur où envoyer ses images.
// `title={null}` quand la page porte déjà le titre du fil. `messageActions` pose
// des gestes sous chaque message, `sendActions` à côté du bouton d'envoi.
// Remplace `Comments::ThreadComponent` (`ui-thread`).
export function Thread({
  comments,
  onSend,
  onEdit,
  onDelete,
  editor,
  title = 'Discussion',
  placeholder = 'Écris un message…',
  sendLabel = 'Envoyer',
  autoFocus = false,
  messageActions,
  sendActions,
  children,
}: {
  comments: Comment[]
  onSend?: (html: string) => Promise<unknown> | void
  onEdit?: (comment: Comment, html: string) => Promise<unknown>
  onDelete?: (comment: Comment) => Promise<unknown>
  editor?: EditorUrls
  title?: string | null
  placeholder?: string
  sendLabel?: string
  autoFocus?: boolean
  messageActions?: (comment: Comment) => ReactNode
  sendActions?: ReactNode
  // Entre les messages et la zone pour écrire (ce qu'on a décidé).
  children?: ReactNode
}) {
  const id = useId()
  const [body, setBody] = useState('')
  const [busy, setBusy] = useState(false)
  const [failed, setFailed] = useState(false)

  const send = async () => {
    if (!onSend || !body.trim()) return
    setBusy(true)
    setFailed(false)
    try {
      await onSend(textToHtml(body))
      setBody('')
    } catch {
      // Le message reste dans la zone : rien de tapé ne se perd.
      setFailed(true)
    } finally {
      setBusy(false)
    }
  }

  return (
    <section className="ui-thr" aria-labelledby={title === null ? undefined : id} aria-label={title === null ? 'Les messages' : undefined}>
      {title !== null && (
        <h2 className="ui-h3" id={id}>
          {title}
          <span className="ui-tab-n">{comments.length}</span>
        </h2>
      )}
      {comments.length === 0 ? (
        <p className="ui-empty">Personne n’a encore écrit ici.</p>
      ) : (
        <ol className="ui-thr-l">
          {comments.map((comment) => (
            <Message key={comment.id} comment={comment} onEdit={onEdit} onDelete={onDelete} editor={editor} actions={messageActions?.(comment)} />
          ))}
        </ol>
      )}
      {children}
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
            autoFocus={autoFocus}
            value={body}
            aria-invalid={failed || undefined}
            aria-describedby={failed ? `${id}-failed` : undefined}
            onChange={(event) => setBody(event.target.value)}
            onKeyDown={(event) => {
              if (event.key === 'Enter' && (event.metaKey || event.ctrlKey)) void send()
            }}
          />
          {failed && (
            <p id={`${id}-failed`} className="ui-error" role="alert">
              Ton message n’est pas parti. Il est gardé ici : regarde le fil, puis réessaie.
            </p>
          )}
          <div className="ui-thr-act">
            {sendActions ? <span className="ui-thr-more">{sendActions}</span> : <span className="ui-hint">⌘ + Entrée pour envoyer</span>}
            <Button type="submit" small variant="primary" loading={busy} disabled={!busy && !body.trim()}>
              {sendLabel}
            </Button>
          </div>
        </form>
      )}
    </section>
  )
}

function Message({
  comment,
  onEdit,
  onDelete,
  editor = { directUploadUrl: '', blobUrlTemplate: '' },
  actions,
}: {
  comment: Comment
  onEdit?: (comment: Comment, html: string) => Promise<unknown>
  onDelete?: (comment: Comment) => Promise<unknown>
  editor?: EditorUrls
  actions?: ReactNode
}) {
  const [draft, setDraft] = useState<string | null>(null)
  const [asking, setAsking] = useState(false)
  const [busy, setBusy] = useState(false)

  // Refusé ou coupé : on reste où l'on en était, `Flash` dit pourquoi.
  const run = async (gesture: Promise<unknown>, done: () => void) => {
    setBusy(true)
    try {
      await gesture
      done()
    } catch {
      // Rien : la saisie est gardée.
    } finally {
      setBusy(false)
    }
  }

  return (
    <li id={`comment-${comment.id}`} className={`ui-thr-c${comment.mine ? ' is-mine' : ''}`}>
      <Avatar person={comment.author} small />
      <div className="ui-thr-m">
        <p className="ui-thr-h">
          <b>{comment.author.name}</b>
          <span className="ui-muted">{comment.at}</span>
        </p>
        {draft === null ? (
          <RichTextView html={comment.html} />
        ) : (
          <RichTextEditor initialHtml={comment.html} onChange={setDraft} label="Corriger ton message" rows="5rem" autofocus {...editor} />
        )}
        {(actions || (comment.editable && (onEdit || onDelete))) && (
          <div className="ui-thr-e">
            {draft === null ? (
              <>
                {actions}
                {comment.editable && onEdit && (
                  <button type="button" className="ui-card-link" onClick={() => setDraft(comment.html)}>
                    Modifier
                  </button>
                )}
                {comment.editable && onDelete && (
                  <button type="button" className="ui-card-link" onClick={() => setAsking(true)}>
                    Supprimer
                  </button>
                )}
              </>
            ) : (
              <>
                <Button small variant="primary" loading={busy} onClick={() => onEdit && void run(onEdit(comment, draft), () => setDraft(null))}>
                  Enregistrer
                </Button>
                <Button small variant="ghost" onClick={() => setDraft(null)}>
                  Annuler
                </Button>
              </>
            )}
          </div>
        )}
        {onDelete && (
          <Confirm
            open={asking}
            title="Supprimer ce message ?"
            confirmLabel="Supprimer"
            danger
            busy={busy}
            onConfirm={() => void run(onDelete(comment), () => setAsking(false))}
            onCancel={() => setAsking(false)}
          >
            Plus personne ne le verra dans ce fil.
          </Confirm>
        )}
      </div>
    </li>
  )
}
