import { useState } from 'react'

import { Button, DateField, Disclosure, TextArea } from '../../ui'
import { useGesture } from './context'
import { Errors, Part, Prose, Remove } from './parts'
import type { DatedNote, PlantProps } from './types'

const RECENT = 5

// Le journal d'une plante, le plus récent en haut : au verger, c'est la dernière
// observation qui compte.
export function DatedNotes({ notes, canEdit }: { notes: NonNullable<PlantProps['notes']>; canEdit: boolean }) {
  const [body, setBody] = useState('')
  const [date, setDate] = useState(notes.today)
  const { errors, busy, run } = useGesture()
  const older = notes.list.slice(RECENT)

  async function add() {
    if (!(await run(notes.createUrl, 'post', { map_note: { body, noted_on: date } }))) return
    setBody('')
    setDate(notes.today)
  }

  return (
    <Part title="Notes datées" count={notes.list.length}>
      {canEdit && (
        <form
          className="ui-ms-box"
          onSubmit={(event) => {
            event.preventDefault()
            void add()
          }}
        >
          <TextArea label="Nouvelle note" hideLabel rows={2} required value={body} placeholder="Bourgeons gelés, première récolte, taille faite…" onChange={(event) => setBody(event.target.value)} />
          <Errors errors={errors} />
          <div className="ui-ms-acts">
            <DateField label="Date de la note" hideLabel value={date} onChange={(event) => setDate(event.target.value)} />
            <Button small type="submit" variant="primary" loading={busy}>
              Ajouter
            </Button>
          </div>
        </form>
      )}
      {notes.list.length === 0 && <p className="ui-hint">Aucune note pour l’instant : ce qu’on observe au fil des saisons s’écrit ici, daté.</p>}
      <NoteList notes={notes.list.slice(0, RECENT)} canEdit={canEdit} />
      {older.length > 0 && (
        <Disclosure summary={older.length === 1 ? 'Voir la note plus ancienne' : `Voir les ${older.length} notes plus anciennes`}>
          <NoteList notes={older} canEdit={canEdit} />
        </Disclosure>
      )}
    </Part>
  )
}

function NoteList({ notes, canEdit }: { notes: DatedNote[]; canEdit: boolean }) {
  return (
    <ul className="ui-ms-list">
      {notes.map((note) => (
        <li key={note.id}>
          <div className="ui-ms-line">
            <div>
              <b>{note.date}</b>
              {note.author && <small>{note.author}</small>}
            </div>
            {canEdit && <Remove label="Supprimer" question={`Supprimer la note du ${note.date} ?`} url={note.url} />}
          </div>
          <Prose text={note.body} />
        </li>
      ))}
    </ul>
  )
}
