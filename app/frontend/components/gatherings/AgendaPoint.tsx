// Un point de l'ordre du jour : une ligne calme (case, titre, porteur), qui
// s'ouvre au clic sur sa description, ses notes et les gestes qui en
// découlent (notes, décision, action). Les gestes rares (modifier, reporter,
// déplacer, supprimer) vivent dans le menu « ⋯ ».
import { router } from '@inertiajs/react'
import { useState, type DragEvent, type FormEvent } from 'react'

import { Button, Confirm, Menu, PeoplePicker, RichTextEditor, RichTextView, type MenuItem } from '../ui'
import { CarrierPicker } from './CarrierPicker'
import { ActionForm, DecisionForm, PointNoteEditor } from './forms'
import type { AgendaList, Attachment, Decision, EditorConfig, Person, Point } from './types'

const keep = { preserveScroll: true, preserveState: true } as const

type Panel = 'note' | 'decision' | 'action' | 'edit' | null

export type PointContext = {
  gatheringId: number
  people: Person[]
  actionPeople: Person[]
  editor: EditorConfig
  futureGatherings: { id: number; label: string }[]
  decisions: Decision[]
  urls: { createAction: string; createDecision: string }
}

export function CheckButton({ done, onToggle, label }: { done: boolean; onToggle: () => void; label: string }) {
  return (
    <button type="button" className="gm-chk" aria-pressed={done} aria-label={label} onClick={onToggle}>
      <svg width="14" height="14" viewBox="0 0 20 20" fill="currentColor" aria-hidden="true">
        <path d="M16.7 5.3a1 1 0 0 1 0 1.4l-8 8a1 1 0 0 1-1.4 0l-4-4a1 1 0 1 1 1.4-1.4L8 12.6l7.3-7.3a1 1 0 0 1 1.4 0z" />
      </svg>
    </button>
  )
}

export function togglePoint(point: Point) {
  router.patch(point.urls.toggle, {}, keep)
}

export function AgendaPoint({
  point,
  list,
  open,
  onToggleOpen,
  context,
  onMove,
  dragging,
  onDragStart,
  onDragEnd,
  onDropBefore,
}: {
  point: Point
  list: AgendaList
  open: boolean
  onToggleOpen: () => void
  context: PointContext
  onMove: (direction: -1 | 1) => void
  dragging: boolean
  onDragStart: () => void
  onDragEnd: () => void
  onDropBefore: () => void
}) {
  const [panel, setPanel] = useState<Panel>(null)
  const [over, setOver] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const decisions = context.decisions.filter((decision) => decision.agendaItemId === point.id)
  const index = list.items.findIndex((item) => item.id === point.id)

  const items: MenuItem[] = [
    { label: 'Modifier le point', onSelect: () => (setPanel('edit'), open || onToggleOpen()) },
    ...(index > 0 ? [{ label: 'Monter', onSelect: () => onMove(-1) }] : []),
    ...(index < list.items.length - 1 ? [{ label: 'Descendre', onSelect: () => onMove(1) }] : []),
    ...(context.futureGatherings.length > 0
      ? [
          { heading: 'Reporter au' },
          ...context.futureGatherings.map((target) => ({
            label: target.label,
            onSelect: () => router.patch(point.urls.move, { target_gathering_id: target.id }, keep),
          })),
        ]
      : []),
    {
      label: 'Supprimer le point',
      danger: true,
      onSelect: () => setDeleting(true),
    },
  ]

  const dropProps = {
    onDragOver: (event: DragEvent) => {
      event.preventDefault()
      setOver(true)
    },
    onDragLeave: () => setOver(false),
    onDrop: (event: DragEvent) => {
      event.preventDefault()
      setOver(false)
      onDropBefore()
    },
  }

  return (
    <li
      className={`gm-pt${point.done ? ' is-done' : ''}${open ? ' is-open' : ''}${dragging ? ' is-dragging' : ''}${over ? ' is-over' : ''}`}
      {...dropProps}
    >
      <div className="gm-pt-h">
        <span
          className="gm-grip"
          draggable
          onDragStart={(event) => {
            event.dataTransfer.effectAllowed = 'move'
            event.dataTransfer.setData('text/plain', String(point.id))
            onDragStart()
          }}
          onDragEnd={onDragEnd}
          title="Glisser pour déplacer le point"
          aria-hidden="true"
        >
          <svg width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
            <circle cx="7" cy="4" r="1.6" />
            <circle cx="13" cy="4" r="1.6" />
            <circle cx="7" cy="10" r="1.6" />
            <circle cx="13" cy="10" r="1.6" />
            <circle cx="7" cy="16" r="1.6" />
            <circle cx="13" cy="16" r="1.6" />
          </svg>
        </span>
        <CheckButton
          done={point.done}
          onToggle={() => togglePoint(point)}
          label={point.done ? `Marquer « ${point.title} » comme non traité` : `Marquer « ${point.title} » comme traité`}
        />
        <div className="gm-pt-body">
          <button type="button" className="gm-pt-main" aria-expanded={open} onClick={onToggleOpen}>
            <span className="gm-pt-t">{point.title}</span>
          </button>
          <div className="gm-pt-meta">
            <CarrierPicker point={point} people={context.people} />
            {point.author && <span>proposé par {point.author}</span>}
            {point.noteHtml && <span className="gm-pt-flag">Notes</span>}
            {decisions.length > 0 && <span className="gm-pt-flag">Décidé</span>}
            {point.attachments.length > 0 && (
              <span>{point.attachments.length === 1 ? '1 pièce jointe' : `${point.attachments.length} pièces jointes`}</span>
            )}
          </div>
        </div>
        <Menu label={`Plus d’actions sur « ${point.title} »`} items={items} />
        <Confirm
          open={deleting}
          title="Supprimer ce point de l’ordre du jour ?"
          confirmLabel="Supprimer"
          danger
          onConfirm={() => router.delete(point.urls.update, { ...keep, onSuccess: () => setDeleting(false), onError: () => setDeleting(false) })}
          onCancel={() => setDeleting(false)}
        >
          {point.title}
        </Confirm>
      </div>

      {open && (
        <div className="gm-pt-b">
          {panel === 'edit' ? (
            <PointEditForm point={point} context={context} onDone={() => setPanel(null)} />
          ) : (
            point.descriptionHtml && <RichTextView html={point.descriptionHtml} className="gm-pt-desc" />
          )}

          <Attachments files={point.attachments} />

          {decisions.map((decision) => (
            <a key={decision.id} className="gm-decided" href={decision.url}>
              <span className="ui-st ui-st-ok">Décidé</span>
              <span>
                <strong>{decision.title}</strong> · {decision.summary}
              </span>
            </a>
          ))}

          {panel === 'note' ? (
            <PointNoteEditor url={point.urls.note} initialHtml={point.noteHtml} editor={context.editor} onDone={() => setPanel(null)} />
          ) : (
            <div className="gm-note">
              <div className="gm-label">Notes de réunion</div>
              {point.noteHtml ? <RichTextView html={point.noteHtml} /> : <p className="gm-muted">Pas encore de notes sur ce point.</p>}
            </div>
          )}

          {point.earlierNotes.length > 0 && (
            <details className="gm-earlier">
              <summary>Notes des rassemblements précédents ({point.earlierNotes.length})</summary>
              {point.earlierNotes.map((note) => (
                <div key={note.date} className="gm-earlier-i">
                  <div className="gm-label">{note.date}</div>
                  <RichTextView html={note.html} />
                </div>
              ))}
            </details>
          )}

          {panel === 'decision' && (
            <DecisionForm
              url={context.urls.createDecision}
              gatheringId={context.gatheringId}
              agendaItemId={point.id}
              fullFormUrl={point.urls.newDecision}
              onDone={() => setPanel(null)}
            />
          )}
          {panel === 'action' && (
            <ActionForm url={context.urls.createAction} people={context.actionPeople} onDone={() => setPanel(null)} />
          )}

          {panel === null && (
            <div className="gm-pt-acts">
              <Button small onClick={() => setPanel('note')}>
                {point.noteHtml ? 'Compléter les notes' : 'Prendre des notes'}
              </Button>
              <Button small onClick={() => setPanel('decision')}>
                Consigner une décision
              </Button>
              <Button small onClick={() => setPanel('action')}>
                Ajouter une action
              </Button>
            </div>
          )}
        </div>
      )}
    </li>
  )
}

function PointEditForm({ point, context, onDone }: { point: Point; context: PointContext; onDone: () => void }) {
  const [title, setTitle] = useState(point.title)
  const [carrier, setCarrier] = useState<number[]>(point.carrier?.id ? [point.carrier.id] : [])
  const [description, setDescription] = useState(point.descriptionHtml ?? '')

  const submit = (event: FormEvent) => {
    event.preventDefault()
    router.patch(
      point.urls.update,
      { agenda_item: { title, carrier_id: carrier[0] ?? '', description } },
      { ...keep, onSuccess: onDone },
    )
  }

  return (
    <form className="gm-form" onSubmit={submit}>
      <label className="gm-field">
        <span className="gm-label">Titre du point</span>
        <input className="ui-input" value={title} onChange={(event) => setTitle(event.target.value)} required />
      </label>
      <PeoplePicker label="Qui le porte" people={context.people} selected={carrier} onChange={setCarrier} />
      <div className="gm-field">
        <span className="gm-label">Description</span>
        <RichTextEditor
          initialHtml={point.descriptionHtml}
          onChange={setDescription}
          label="Description du point"
          directUploadUrl={context.editor.directUploadUrl}
          blobUrlTemplate={context.editor.blobUrlTemplate}
          rows="6rem"
        />
      </div>
      <div className="gm-form-act">
        <Button small variant="primary" type="submit">
          Enregistrer
        </Button>
        <Button small variant="ghost" onClick={onDone}>
          Annuler
        </Button>
      </div>
    </form>
  )
}

// Les pièces jointes d'un point, cliquables (nouvel onglet).
export function Attachments({ files }: { files: Attachment[] }) {
  if (files.length === 0) return null
  return (
    <ul className="gm-files" aria-label="Pièces jointes">
      {files.map((file) => (
        <li key={file.id}>
          <a href={file.url} target="_blank" rel="noopener" className="gm-file">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true">
              <path
                strokeLinecap="round"
                strokeLinejoin="round"
                d="M15.172 7l-6.586 6.586a2 2 0 102.828 2.828l6.414-6.586a4 4 0 00-5.656-5.656l-6.415 6.585a6 6 0 108.486 8.486L20.5 13"
              />
            </svg>
            <span className="gm-file-n">{file.name}</span>
            <span className="gm-muted gm-small">{file.size}</span>
          </a>
        </li>
      ))}
    </ul>
  )
}
