import { router } from '@inertiajs/react'
import { Fragment, useState } from 'react'

import { keepScroll } from '../../utils/visits'
import { Button, Card, Empty, RichTextEditor, RichTextView } from '../ui'

export type Note = { html: string | null; source: string; url: string; saved: boolean; editor: { directUploadUrl: string; blobUrlTemplate: string } }

// La note du jour pour qui veille : elle se lit, puis s'écrit sur place. Vidée,
// elle s'efface.
export function WatchNote({ note, date, editable }: { note: Note; date: string; editable: boolean }) {
  const [text, setText] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const save = () => {
    setBusy(true)
    router.visit(note.url, {
      ...keepScroll,
      preserveState: true,
      method: note.saved ? 'patch' : 'post',
      data: { watchman_note: { date, note: text ?? '' } },
      onSuccess: () => setText(null),
      onFinish: () => setBusy(false),
    })
  }

  return (
    <Card title="Note pour la veille">
      {text === null ? (
        // Deux clés : sinon « Enregistrer » reprendrait le bouton, et le focus,
        // de « Écrire une note ».
        <Fragment key="read">
          {note.html ? <RichTextView html={note.html} /> : <Empty>Pas de note pour ce jour.</Empty>}
          {editable && (
            <div className="ui-dy-act">
              <Button small icon={note.saved ? 'pencil' : 'plus'} onClick={() => setText(note.source)}>
                {note.saved ? 'Modifier la note' : 'Écrire une note'}
              </Button>
            </div>
          )}
        </Fragment>
      ) : (
        <Fragment key="write">
          <RichTextEditor label="Note pour la veille" initialHtml={note.source} onChange={setText} autofocus {...note.editor} />
          <div className="ui-dy-act">
            <Button variant="primary" loading={busy} onClick={save}>
              Enregistrer
            </Button>
            <Button variant="ghost" onClick={() => setText(null)}>
              Annuler
            </Button>
          </div>
        </Fragment>
      )}
    </Card>
  )
}
