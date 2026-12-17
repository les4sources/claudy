// Un point de l'ordre du jour : une ligne calme (case, titre, porteur), qui
// s'ouvre au clic sur sa description, ses notes et les gestes qui en
// découlent (notes, décision, action). Les gestes rares (modifier, reporter,
// déplacer, supprimer) vivent dans le menu « ⋯ ».
import { router } from '@inertiajs/react'
import { useState, type DragEvent, type FormEvent } from 'react'

import { Avatar, Menu, PeoplePicker, RichTextEditor, RichTextView, type MenuItem } from '../ui'
import { ActionForm, DecisionForm, PointNoteEditor } from './forms'
import type { AgendaList, Decision, EditorConfig, Person, Point } from './types'

const keep = { preserveScroll: true, preserveState: true } as const

type Panel = 'note' | 'decision' | 'action' | 'edit' | null

export type PointContext = {
  gatheringId: number
  people: Person[]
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
      onSelect: () => {
        if (window.confirm('Supprimer ce point de l’ordre du jour ?')) router.delete(point.urls.update, keep)
      },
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
        <button type="button" className="gm-pt-main" aria-expanded={open} onClick={onToggleOpen}>
          <span className="gm-pt-t">{point.title}</span>
          <span className="gm-pt-meta">
            <span className="gm-pt-who">
              {point.carrier ? <Avatar person={point.carrier} small /> : <span className="ui-av ui-av-s gm-av-none" aria-hidden="true">?</span>}
              {point.carrier ? `porté par ${point.carrier.name}` : 'personne ne le porte'}
            </span>
            {point.author && <span>proposé par {point.author}</span>}
            {point.noteHtml && <span className="gm-pt-flag">Notes</span>}
            {decisions.length > 0 && <span className="gm-pt-flag">Décidé</span>}
            {point.hasAttachments && <span>Pièce jointe</span>}
          </span>
        </button>
        <Menu label={`Plus d’actions sur « ${point.title} »`} items={items} />
      </div>

      {open && (
        <div className="gm-pt-b">
          {panel === 'edit' ? (
            <PointEditForm point={point} context={context} onDone={() => setPanel(null)} />
          ) : (
            point.descriptionHtml && <RichTextView html={point.descriptionHtml} className="gm-pt-desc" />
          )}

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
            <ActionForm url={context.urls.createAction} people={context.people} onDone={() => setPanel(null)} />
          )}

          {panel === null && (
            <div className="gm-pt-acts">
              <button type="button" className="ui-btn ui-btn-s" onClick={() => setPanel('note')}>
                {point.noteHtml ? 'Compléter les notes' : 'Prendre des notes'}
              </button>
              <button type="button" className="ui-btn ui-btn-s" onClick={() => setPanel('decision')}>
                Consigner une décision
              </button>
              <button type="button" className="ui-btn ui-btn-s" onClick={() => setPanel('action')}>
                Ajouter une action
              </button>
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
        <button className="ui-btn ui-btn-s ui-btn-p" type="submit">
          Enregistrer
        </button>
        <button className="ui-btn ui-btn-s gm-ghost" type="button" onClick={onDone}>
          Annuler
        </button>
      </div>
    </form>
  )
}
