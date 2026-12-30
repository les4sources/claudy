// Les notes d'un projet : des textes qu'on corrige à plusieurs, et dont
// l'historique garde chaque version.
import { Link } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { ActionButton, Button, Confirm, Disclosure, Icon, Menu, RichTextEditor, RichTextView, TextField, UnsavedGuard } from '../ui'
import { Back } from './Topics'
import type { Note, NoteRow } from './types'
import { useSend } from './useSend'
import { authorName, namesOf } from './words'

export function Notes({ notes, note, listUrl, onWriting }: { notes: NoteRow[]; note: Note | null; listUrl: string; onWriting: (writing: boolean) => void }) {
  if (note) return <NoteView key={note.id} note={note} count={notes.length} listUrl={listUrl} onWriting={onWriting} />
  if (notes.length === 0) return <p className="pj-none">Aucune note. Écris la première en bas de la page.</p>
  return (
    <section className="pj-sec" aria-label="Les notes">
      <ul className="pj-list">
        {notes.map((row) => (
          <li key={row.id} className={row.fresh ? 'is-new' : undefined}>
            <Link className="pj-row" href={row.url}>
              <Icon name="book" size={22} />
              <span className="pj-row-m">
                <strong>{row.title}</strong>
                {row.excerpt && <span className="pj-cut">{row.excerpt}</span>}
              </span>
              <span className="pj-when">
                {authorName(row.who)}, {row.at}
              </span>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  )
}

function NoteView({ note, count, listUrl, onWriting }: { note: Note; count: number; listUrl: string; onWriting: (writing: boolean) => void }) {
  const [editing, setEditingHere] = useState(note.writing)
  const setEditing = (next: boolean) => {
    setEditingHere(next)
    onWriting(next)
  }
  const [deleting, setDeleting] = useState(false)
  const { busy, send } = useSend()

  return (
    <section className="pj-sec">
      {count > 1 && <Back href={listUrl} label={`Les ${count} notes`} />}
      {editing ? (
        <NoteForm note={note} onClose={() => setEditing(false)} />
      ) : (
        <>
          <div className="pj-title">
            <h2 className="pj-h2 pj-h2-l">{note.title}</h2>
            <Menu label="Gestes sur la note" items={[{ label: 'Supprimer la note', icon: 'trash', danger: true, onSelect: () => setDeleting(true) }]} />
          </div>
          <p className="pj-when">
            Modifiée {note.at} par {namesOf([note.who])}
          </p>
          {note.html ? <RichTextView className="pj-prose" html={note.html} /> : <p className="pj-none">Rien d’écrit pour l’instant.</p>}
          <Button small icon="pencil" onClick={() => setEditing(true)}>
            Modifier la note
          </Button>
          {note.former.length > 0 && (
            <div className="pj-former">
              <Disclosure summary="Versions d’avant" count={note.former.length}>
                {note.former.map((version) => (
                  <Disclosure key={version.id} summary={`${authorName(version.who)}, ${version.at}`}>
                    <h3 className="ui-h3">{version.title}</h3>
                    <RichTextView html={version.html} />
                    <div className="pj-acts">
                      <ActionButton small icon="undo" href={note.restoreUrl} data={{ version: version.id }}>
                        Remettre ce texte
                      </ActionButton>
                    </div>
                  </Disclosure>
                ))}
              </Disclosure>
            </div>
          )}
        </>
      )}
      <Confirm open={deleting} title={`Supprimer « ${note.title} » ?`} confirmLabel="Supprimer la note" danger busy={busy} onConfirm={() => void send('delete', note.url)} onCancel={() => setDeleting(false)}>
        Elle quitte le projet, avec ses versions d’avant.
      </Confirm>
    </section>
  )
}

function NoteForm({ note, onClose }: { note: Note; onClose: () => void }) {
  const [title, setTitle] = useState(note.title)
  const [body, setBody] = useState(note.editableHtml)
  const [typed, setTyped] = useState(false)
  const { busy, send } = useSend()

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    if (title.trim() && (await send('patch', note.url, { note: { title, body } }))) onClose()
  }

  return (
    <form className="pj-noteform" onSubmit={submit}>
      <UnsavedGuard dirty={typed && !busy} />
      <TextField
        label="Titre"
        autoComplete="off"
        value={title}
        onChange={(event) => {
          setTitle(event.target.value)
          setTyped(true)
        }}
      />
      <RichTextEditor
        label="Texte de la note"
        placeholder="Écris ici…"
        autofocus
        rows="16rem"
        initialHtml={note.editableHtml}
        onChange={(html) => {
          setBody(html)
          setTyped(html !== note.editableHtml)
        }}
        {...note.editor}
      />
      <div className="pj-acts">
        <Button type="submit" variant="primary" loading={busy} disabled={!busy && !title.trim()}>
          Enregistrer
        </Button>
        <Button onClick={onClose}>Annuler</Button>
      </div>
    </form>
  )
}
