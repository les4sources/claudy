// Les onglets d'écriture : notes partagées, compte-rendu, discussion.
import { router } from '@inertiajs/react'
import { useRef, useState, type FormEvent } from 'react'

import { ActionButton, Avatar, Button, RichTextEditor, RichTextView } from '../ui'
import type { AgendaList, Comment, Decision, EditorConfig } from './types'

const keep = { preserveScroll: true, preserveState: true } as const

type SaveState = 'idle' | 'dirty' | 'saving' | 'saved' | 'error'

const SAVE_LABELS: Record<SaveState, string> = {
  idle: '',
  dirty: 'Modifications pas encore enregistrées',
  saving: 'Enregistrement…',
  saved: 'Enregistré',
  error: 'L’enregistrement a échoué, réessaie.',
}

// Un texte riche du rassemblement (notes, compte-rendu), enregistré tout seul
// deux secondes après la dernière frappe, ou au bouton.
function AutosavedText({
  url,
  param,
  initialHtml,
  editor,
  label,
  placeholder,
  editorKey,
  startDirty = false,
}: {
  url: string
  param: 'notes' | 'report'
  initialHtml: string | null
  editor: EditorConfig
  label: string
  placeholder: string
  editorKey?: string
  startDirty?: boolean
}) {
  const [state, setState] = useState<SaveState>(startDirty ? 'dirty' : 'idle')
  const html = useRef(initialHtml ?? '')
  const timer = useRef<number | null>(null)

  const save = () => {
    if (timer.current) window.clearTimeout(timer.current)
    setState('saving')
    router.patch(
      url,
      { gathering: { [param]: html.current } },
      { ...keep, async: true, onSuccess: () => setState('saved'), onError: () => setState('error'), onNetworkError: () => setState('error') },
    )
  }

  return (
    <div className="gm-writing">
      <RichTextEditor
        key={editorKey}
        initialHtml={initialHtml}
        label={label}
        placeholder={placeholder}
        directUploadUrl={editor.directUploadUrl}
        blobUrlTemplate={editor.blobUrlTemplate}
        rows="18rem"
        onChange={(value) => {
          html.current = value
          setState('dirty')
          if (timer.current) window.clearTimeout(timer.current)
          timer.current = window.setTimeout(save, 2000)
        }}
      />
      <div className="gm-form-act">
        <Button small variant="primary" onClick={save} loading={state === 'saving'}>
          Enregistrer
        </Button>
        <span className="gm-save-state" role="status">
          {SAVE_LABELS[state]}
        </span>
      </div>
    </div>
  )
}

export function SharedNotes({ url, html, editor }: { url: string; html: string | null; editor: EditorConfig }) {
  return (
    <section className="ui-card gm-tab-card" aria-label="Notes partagées">
      <p className="gm-muted">
        Chacun complète ces notes. Elles s’enregistrent toutes seules ; si deux personnes écrivent en même temps, c’est la
        dernière version enregistrée qui reste.
      </p>
      <AutosavedText
        url={url}
        param="notes"
        initialHtml={html}
        editor={editor}
        label="Notes partagées"
        placeholder="Écris ici ce que tout le monde doit retrouver…"
      />
    </section>
  )
}

const escapeHtml = (text: string) =>
  text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')

// Un premier jet de compte-rendu : chaque point avec ses notes, puis les
// décisions. Rien n'est enregistré tant qu'on n'a pas relu.
export function draftReport(lists: AgendaList[], decisions: Decision[]): string {
  const parts: string[] = []
  lists.forEach((list) => {
    const withNotes = list.items.filter((item) => item.noteHtml)
    if (withNotes.length === 0) return
    parts.push(`<h2>${escapeHtml(list.label)}</h2>`)
    withNotes.forEach((item) => {
      parts.push(`<h3>${escapeHtml(item.title)}</h3>`)
      // Notes déjà assainies par Action Text, dans leur enveloppe de mise en page.
      parts.push((item.noteHtml ?? '').replace(/^\s*<div class="lexxy-content prose">\s*|\s*<\/div>\s*$/g, ''))
    })
  })
  if (decisions.length > 0) {
    parts.push('<h2>Décisions</h2><ul>')
    decisions.forEach((decision) =>
      parts.push(`<li><strong>${escapeHtml(decision.title)}</strong> : ${escapeHtml(decision.summary)}</li>`),
    )
    parts.push('</ul>')
  }
  return parts.join('\n')
}

export function Report({
  url,
  html,
  editor,
  lists,
  decisions,
}: {
  url: string
  html: string | null
  editor: EditorConfig
  lists: AgendaList[]
  decisions: Decision[]
}) {
  const [draft, setDraft] = useState<string | null>(null)
  const canDraft = lists.some((list) => list.items.some((item) => item.noteHtml)) || decisions.length > 0

  return (
    <section className="ui-card gm-tab-card" aria-label="Compte-rendu">
      <p className="gm-muted">
        Ce qui s’est dit, pour qui n’était pas là. Tu peux partir des notes prises sur chaque point, puis retoucher.
      </p>
      {canDraft && !html && draft === null && (
        <div>
          <Button small variant="primary" onClick={() => setDraft(draftReport(lists, decisions))}>
            Préremplir depuis les notes des points
          </Button>
        </div>
      )}
      <AutosavedText
        key={draft === null ? 'saved' : 'draft'}
        editorKey={draft === null ? 'saved' : 'draft'}
        startDirty={draft !== null}
        url={url}
        param="report"
        initialHtml={draft ?? html}
        editor={editor}
        label="Compte-rendu"
        placeholder="Le compte-rendu du rassemblement… (le Markdown collé est mis en forme)"
      />
    </section>
  )
}

export function Discussion({
  comments,
  url,
  gatheringId,
  editor,
}: {
  comments: Comment[]
  url: string
  gatheringId: number
  editor: EditorConfig
}) {
  const [body, setBody] = useState('')
  const [round, setRound] = useState(0)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!body.replace(/<[^>]*>/g, '').trim()) return
    router.post(
      url,
      { comment: { body, commentable_type: 'Gathering', commentable_id: gatheringId } },
      {
        ...keep,
        onSuccess: () => {
          setBody('')
          setRound(round + 1)
        },
      },
    )
  }

  return (
    <section className="ui-card gm-tab-card" aria-label="Discussion">
      {comments.length === 0 ? (
        <p className="gm-muted">Pas encore de message. Une question avant ou après la réunion ? Écris-la ici.</p>
      ) : (
        <ol className="gm-comments">
          {comments.map((comment) => (
            <li key={comment.id}>
              <Avatar person={comment.author} />
              <div className="gm-comment-m">
                <div className="gm-comment-h">
                  <strong>{comment.author.name}</strong>
                  <span className="gm-muted" title={comment.at}>
                    {comment.ago}
                  </span>
                  {comment.editable && (
                    <span className="gm-push">
                      <ActionButton
                        href={comment.url}
                        method="delete"
                        variant="ghost"
                        small
                        confirm={{ title: 'Supprimer ce message ?', text: 'Il disparaît pour tout le monde.', confirmLabel: 'Supprimer', danger: true }}
                      >
                        Supprimer
                      </ActionButton>
                    </span>
                  )}
                </div>
                {comment.html && <RichTextView html={comment.html} />}
              </div>
            </li>
          ))}
        </ol>
      )}
      <form className="gm-form" onSubmit={submit}>
        <div className="gm-field">
          <span className="gm-label">Ton message</span>
          <RichTextEditor
            key={round}
            initialHtml=""
            onChange={setBody}
            label="Ton message"
            directUploadUrl={editor.directUploadUrl}
            blobUrlTemplate={editor.blobUrlTemplate}
            rows="5rem"
          />
        </div>
        <div className="gm-form-act">
          <Button small variant="primary" type="submit">
            Envoyer
          </Button>
        </div>
      </form>
    </section>
  )
}
