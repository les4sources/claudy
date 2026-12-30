// Une note du séjour : on vient d'abord la LIRE. Un clic dessus (ou sur
// l'invite) ouvre la saisie, fermée à l'ouverture de la fiche.
//
// Trois notes, trois visages, pour ne jamais écrire dans la mauvaise : le
// post-it jaune de l'équipe, le bloc clair que le client lit, et la note
// comptable (des coordonnées à recopier).
import { useRef, useState } from 'react'

import { RichTextEditor, RichTextView } from '../ui'
import { ActForm } from './parts'
import type { Note, Sheet } from './types'

export function NoteBlock({
  note,
  field,
  label,
  placeholder,
  empty,
  look,
  editor,
}: {
  note: Note
  field: 'internal_notes' | 'public_notes' | 'accounting_notes'
  label: string
  placeholder: string
  empty: string
  look: 'postit' | 'plain'
  editor: Sheet['editor']
}) {
  const [open, setOpen] = useState(false)
  const draft = useRef(note.html ?? '')
  return (
    <details
      className="ui-sd-note"
      open={open}
      onToggle={(event) => {
        if (event.target !== event.currentTarget) return
        draft.current = note.html ?? ''
        setOpen(event.currentTarget.open)
      }}
    >
      <summary>
        {note.html ? (
          <RichTextView html={note.html} className={look === 'postit' ? 'ui-postit ui-postit-yellow ui-prose' : 'ui-sd-public ui-prose'} />
        ) : (
          <span className={`ui-sd-note-empty${look === 'postit' ? '' : ' is-public'}`}>{empty}</span>
        )}
      </summary>
      {open && (
        <ActForm url={note.url} method="patch" className="ui-sd-note-form" data={() => ({ stay: { [field]: draft.current } })} submit="Enregistrer la note" onDone={() => setOpen(false)}>
          <RichTextEditor
            initialHtml={note.html}
            onChange={(html) => {
              draft.current = html
            }}
            label={label}
            placeholder={placeholder}
            directUploadUrl={editor.directUploadUrl}
            blobUrlTemplate={editor.blobUrlTemplate}
            rows="6rem"
            simple={field !== 'accounting_notes'}
            autofocus
          />
        </ActForm>
      )}
    </details>
  )
}
