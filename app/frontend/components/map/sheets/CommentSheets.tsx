import { useState } from 'react'

import { Avatar, Button, Status, TextArea } from '../../ui'
import { useGesture, useSheet } from './context'
import { Errors, Prose, Remove, SheetFrame } from './parts'
import type { CommentNewProps, CommentProps } from './types'

// Le point et son premier message naissent ensemble : fermer la fiche ne laisse
// aucun point vide sur la carte.
export function CommentNewSheet({ sheet }: { sheet: CommentNewProps }) {
  const { view } = useSheet()
  const [body, setBody] = useState('')
  const { errors, busy, run } = useGesture()
  return (
    <SheetFrame over="Commentaires" title={sheet.title}>
      <form
        className="ui-ms-form"
        onSubmit={(event) => {
          event.preventDefault()
          void run(sheet.url, 'post', { ...sheet.point, map_comment: { body } })
        }}
      >
        <TextArea label="Premier message" rows={4} required autoFocus value={body} placeholder="Ce qu’il y a à dire de cet endroit…" onChange={(event) => setBody(event.target.value)} />
        <Errors errors={errors} />
        <div className="ui-ms-foot">
          <Button variant="ghost" onClick={() => view.act((map) => map.closePanel())}>
            Annuler
          </Button>
          <Button type="submit" variant="primary" loading={busy}>
            Publier
          </Button>
        </div>
      </form>
    </SheetFrame>
  )
}

export function CommentSheet({ sheet }: { sheet: CommentProps }) {
  const [body, setBody] = useState('')
  const reply = useGesture()
  const toggle = useGesture()
  const { urls, canEdit, resolved } = sheet

  async function send() {
    if (urls && (await reply.run(urls.reply, 'post', { map_comment: { body } }))) setBody('')
  }

  return (
    <SheetFrame over="Commentaires" title={sheet.title} aside={resolved && <Status kind="ok" label={resolved} />}>
      {sheet.messages.length === 0 && <p className="ui-hint">Ce point n’a plus de message.</p>}
      <ul className="ui-ms-talk">
        {sheet.messages.map((message) => (
          <li key={message.id}>
            <Avatar person={message.avatar} small />
            <div>
              <p>
                <b>{message.author}</b> <small title={message.at}>{message.ago}</small>
              </p>
              <Prose text={message.body} />
              {message.removeUrl && canEdit && (
                <Remove
                  label="Supprimer"
                  question={message.root ? 'Supprimer ce commentaire, tout son fil et son point ?' : 'Supprimer ce message ?'}
                  url={message.removeUrl}
                />
              )}
            </div>
          </li>
        ))}
      </ul>
      {urls && canEdit && (
        <form
          className="ui-ms-form"
          onSubmit={(event) => {
            event.preventDefault()
            void send()
          }}
        >
          <TextArea label="Ta réponse" hideLabel rows={2} required value={body} placeholder="Ta réponse…" onChange={(event) => setBody(event.target.value)} />
          <Errors errors={[...reply.errors, ...toggle.errors]} />
          <div className="ui-ms-foot">
            <Button loading={toggle.busy} onClick={() => void toggle.run(urls.toggle, 'post')}>
              {resolved ? 'Rouvrir' : 'Marquer comme résolu'}
            </Button>
            <Button type="submit" variant="primary" loading={reply.busy}>
              Répondre
            </Button>
          </div>
        </form>
      )}
    </SheetFrame>
  )
}
