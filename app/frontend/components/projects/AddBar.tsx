// Une seule barre pour tout ajouter, au pied de la page. Elle propose d'abord
// ce qu'on est en train de regarder.
import { useEffect, useId, useRef, useState, type DragEvent, type FormEvent } from 'react'

import { Button, SearchableSelect, TextArea } from '../ui'
import type { Space, View } from './types'
import { useSend } from './useSend'

export type AddKind = 'task' | 'topic' | 'note' | 'document'

const KINDS: Record<AddKind, { label: string; prompt: string }> = {
  task: { label: 'Tâche', prompt: 'Qu’y a-t-il à faire ?' },
  topic: { label: 'Discussion', prompt: 'De quoi veux-tu parler ?' },
  note: { label: 'Note', prompt: 'Titre de la note' },
  document: { label: 'Document', prompt: '' },
}

export const kindFor = (view: View): AddKind => (({ now: 'task', tasks: 'task', topics: 'topic', notes: 'note', documents: 'document' }) as const)[view]

export function AddBar({
  kind,
  focused,
  onKind,
  projectId,
  bundles,
  draft,
  urls,
}: {
  kind: AddKind
  // Le champ prend le focus dès qu'il s'affiche (on vient de choisir quoi ajouter).
  focused: boolean
  onKind: (kind: AddKind) => void
  projectId: number
  bundles: Space['bundles']
  draft: Space['draft']
  urls: Space['urls']
}) {
  const [title, setTitle] = useState(draft?.title ?? '')
  const [body, setBody] = useState('')
  const [bundle, setBundle] = useState(String(bundles[0]?.value ?? ''))
  const { busy, send } = useSend()
  const field = useRef<HTMLInputElement>(null)
  const id = useId()
  useEffect(() => {
    if (focused) field.current?.focus({ preventScroll: true })
  }, [focused, kind])
  // Le groupe choisi vient d'être supprimé : on revient au premier.
  const group = bundles.some(({ value }) => String(value) === bundle) ? bundle : String(bundles[0]?.value ?? '')

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    const name = title.trim()
    if (!name) return field.current?.focus()
    // Une discussion ou une note qui naît s'ouvre : la page repart à neuf.
    const fresh = { preserveState: false, preserveScroll: false }
    if (kind === 'topic') return void send('post', urls.topics, { topic: { title: name, body, task_id: draft?.taskId ?? '' } }, fresh)
    if (kind === 'note') return void send('post', urls.notes, { note: { title: name } }, fresh)
    if (await send('post', urls.tasks, { task: { name, bundle_id: group, project_id: projectId } })) {
      // Déjà en train d'écrire la suivante : on n'y touche pas.
      setTitle((now) => (now.trim() === name ? '' : now))
      field.current?.focus()
    }
  }

  return (
    <div className="pj-add">
      <div className="pj-kinds" role="group" aria-label="Que veux-tu ajouter ?">
        {(Object.keys(KINDS) as AddKind[]).map((key) => (
          <button key={key} type="button" className="pj-chip" aria-pressed={kind === key} onClick={() => onKind(key)}>
            {KINDS[key].label}
          </button>
        ))}
      </div>
      {kind === 'document' ? (
        <DropZone busy={busy} onFiles={(files) => void send('post', urls.documents, { files }, { forceFormData: true })} />
      ) : (
        <form onSubmit={submit}>
          <div className="pj-add-r">
            <label className="ui-sr" htmlFor={id}>
              {KINDS[kind].prompt}
            </label>
            <input ref={field} id={id} className="ui-input" type="text" autoComplete="off" placeholder={KINDS[kind].prompt} value={title} onChange={(event) => setTitle(event.target.value)} />
            {kind === 'task' && bundles.length > 1 && (
              <div className="pj-add-g">
                <SearchableSelect label="Dans quel groupe" hideLabel options={bundles} value={group} onChange={setBundle} />
              </div>
            )}
            <Button type="submit" variant="primary" loading={busy}>
              {kind === 'topic' ? 'Lancer' : 'Ajouter'}
            </Button>
          </div>
          {kind === 'topic' && title.trim() && (
            <TextArea label="Ton message" hideLabel rows={2} placeholder="Ton message (facultatif)" value={body} onChange={(event) => setBody(event.target.value)} />
          )}
        </form>
      )}
    </div>
  )
}

function DropZone({ busy, onFiles }: { busy: boolean; onFiles: (files: File[]) => void }) {
  const [over, setOver] = useState(false)
  const take = (list: FileList | null) => {
    const files = Array.from(list ?? [])
    if (files.length > 0) onFiles(files)
  }
  return (
    <label
      className={`pj-drop${over ? ' is-over' : ''}`}
      aria-busy={busy || undefined}
      onDragOver={(event) => {
        event.preventDefault()
        setOver(true)
      }}
      onDragLeave={() => setOver(false)}
      onDrop={(event: DragEvent) => {
        event.preventDefault()
        setOver(false)
        take(event.dataTransfer.files)
      }}
    >
      {busy ? 'Envoi en cours…' : 'Choisis un ou plusieurs fichiers, ou dépose-les ici'}
      <input
        type="file"
        multiple
        className="ui-sr"
        disabled={busy}
        onChange={(event) => {
          take(event.target.files)
          event.target.value = ''
        }}
      />
    </label>
  )
}
