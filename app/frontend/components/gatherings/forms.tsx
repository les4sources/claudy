// Petits formulaires de la page d'un rassemblement, partagés par la page et le
// mode réunion : ajouter une action, consigner une décision, écrire les notes
// d'un point. Chacun poste vers le contrôleur Rails de toujours, qui
// redirige vers la page : Inertia recharge les props sans perdre l'état.
import { router } from '@inertiajs/react'
import { useEffect, useRef, useState, type FormEvent } from 'react'

import { PeoplePicker, RichTextEditor } from '../ui'
import type { EditorConfig, Person } from './types'

const keep = { preserveScroll: true, preserveState: true } as const

export function ActionForm({
  url,
  people,
  defaultLabel = '',
  onDone,
  onAdded,
  compact = false,
}: {
  url: string
  people: Person[]
  defaultLabel?: string
  onDone?: () => void
  // Appelé quand l'action est enregistrée, avec la place du champ « Quoi »
  // (l'envol vers le tiroir, en mode réunion).
  onAdded?: (label: string, from: DOMRect | undefined) => void
  compact?: boolean
}) {
  const [label, setLabel] = useState(defaultLabel)
  const input = useRef<HTMLInputElement>(null)
  const [humanIds, setHumanIds] = useState<number[]>([])
  const [busy, setBusy] = useState(false)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!label.trim()) return
    const sent = label.trim()
    setBusy(true)
    router.post(
      url,
      { gathering_action: { label: sent, human_ids: humanIds } },
      {
        ...keep,
        onSuccess: () => {
          onAdded?.(sent, input.current?.getBoundingClientRect())
          setLabel('')
          setHumanIds([])
          onDone?.()
        },
        onFinish: () => setBusy(false),
      },
    )
  }

  return (
    <form className={`gm-form${compact ? ' is-compact' : ''}`} onSubmit={submit}>
      <label className="gm-field">
        <span className="gm-label">Quoi</span>
        <input
          ref={input}
          className="ui-input"
          value={label}
          onChange={(event) => setLabel(event.target.value)}
          placeholder="Qui fait quoi ?"
          required
        />
      </label>
      <PeoplePicker label="Qui" people={people} selected={humanIds} onChange={setHumanIds} multiple />
      <div className="gm-form-act">
        <button className="ui-btn ui-btn-s ui-btn-p" type="submit" disabled={busy}>
          Ajouter l’action
        </button>
        {onDone && (
          <button className="ui-btn ui-btn-s gm-ghost" type="button" onClick={onDone}>
            Annuler
          </button>
        )}
      </div>
    </form>
  )
}

export function DecisionForm({
  url,
  gatheringId,
  agendaItemId,
  fullFormUrl,
  onDone,
}: {
  url: string
  gatheringId: number
  agendaItemId: number | null
  fullFormUrl: string
  onDone?: () => void
}) {
  const [title, setTitle] = useState('')
  const [summary, setSummary] = useState('')
  const [busy, setBusy] = useState(false)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!title.trim() || !summary.trim()) return
    setBusy(true)
    router.post(
      url,
      { decision: { title: title.trim(), summary: summary.trim(), gathering_id: gatheringId, agenda_item_id: agendaItemId } },
      {
        ...keep,
        onSuccess: () => {
          setTitle('')
          setSummary('')
          onDone?.()
        },
        onFinish: () => setBusy(false),
      },
    )
  }

  return (
    <form className="gm-form" onSubmit={submit}>
      <label className="gm-field">
        <span className="gm-label">La décision, en quelques mots</span>
        <input className="ui-input" value={title} onChange={(event) => setTitle(event.target.value)} required />
      </label>
      <label className="gm-field">
        <span className="gm-label">Ce qu’on a tranché</span>
        <textarea
          className="ui-input gm-textarea"
          rows={3}
          value={summary}
          onChange={(event) => setSummary(event.target.value)}
          required
        />
      </label>
      <div className="gm-form-act">
        <button className="ui-btn ui-btn-s ui-btn-p" type="submit" disabled={busy}>
          Consigner la décision
        </button>
        {onDone && (
          <button className="ui-btn ui-btn-s gm-ghost" type="button" onClick={onDone}>
            Annuler
          </button>
        )}
        <a className="gm-link gm-form-more" href={fullFormUrl}>
          Formulaire complet
        </a>
      </div>
    </form>
  )
}

// Notes d'un point : enregistrées au bouton (page) ou au fil de l'eau
// (`autosave`, mode réunion : 1,5 s après la dernière frappe).
export function PointNoteEditor({
  url,
  initialHtml,
  editor,
  onDone,
  autosave = false,
  rows,
}: {
  url: string
  initialHtml: string | null
  editor: EditorConfig
  onDone?: () => void
  autosave?: boolean
  rows?: string
}) {
  const [html, setHtml] = useState(initialHtml ?? '')
  const [state, setState] = useState<'idle' | 'dirty' | 'saving' | 'saved'>('idle')
  const timer = useRef<number | null>(null)
  const pending = useRef<string | null>(null)

  const save = (body: string, after?: () => void) => {
    pending.current = null
    setState('saving')
    router.patch(
      url,
      { agenda_item_note: { body } },
      {
        ...keep,
        // Ne pas être annulé par le geste suivant (« Traité, point suivant »).
        async: true,
        onSuccess: () => {
          setState('saved')
          after?.()
        },
        onError: () => setState('dirty'),
      },
    )
  }

  // Quitter le point (point suivant, fermeture) avant la fin du délai :
  // ce qui a été tapé part quand même.
  useEffect(
    () => () => {
      if (timer.current) window.clearTimeout(timer.current)
      if (pending.current !== null) save(pending.current)
    },
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [],
  )

  const change = (value: string) => {
    setHtml(value)
    setState('dirty')
    if (!autosave) return
    pending.current = value
    if (timer.current) window.clearTimeout(timer.current)
    timer.current = window.setTimeout(() => save(value), 1500)
  }

  return (
    <div className="gm-note-editor">
      <RichTextEditor
        initialHtml={initialHtml}
        onChange={change}
        label="Notes de réunion"
        placeholder="Ce qui s’est dit sur ce point…"
        directUploadUrl={editor.directUploadUrl}
        blobUrlTemplate={editor.blobUrlTemplate}
        autofocus={!autosave}
        rows={rows}
      />
      <div className="gm-form-act">
        {autosave ? (
          <span className="gm-save-state" role="status">
            {state === 'saving' ? 'Enregistrement…' : state === 'saved' ? 'Enregistré' : state === 'dirty' ? 'Modifié' : ''}
          </span>
        ) : (
          <>
            <button
              className="ui-btn ui-btn-s ui-btn-p"
              type="button"
              disabled={state === 'saving'}
              onClick={() => save(html, onDone)}
            >
              Enregistrer les notes
            </button>
            {onDone && (
              <button className="ui-btn ui-btn-s gm-ghost" type="button" onClick={onDone}>
                Annuler
              </button>
            )}
          </>
        )}
      </div>
    </div>
  )
}
