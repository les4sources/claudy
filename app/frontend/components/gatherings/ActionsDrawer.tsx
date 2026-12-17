// Tiroir des actions, en bas du mode réunion (Michael 2026-12-17) : replié,
// une barre qui compte les actions ; déplié, la liste pour cocher, corriger
// (quoi, qui) ou supprimer d'un geste, sans quitter le point en cours. Les
// actions ajoutées depuis l'ouverture du mode réunion passent en tête.
import { router } from '@inertiajs/react'
import { useEffect, useRef, useState, type FormEvent } from 'react'

import { AvatarStack, PeoplePicker } from '../ui'
import { CheckButton } from './AgendaPoint'
import type { GatheringAction, Person } from './types'

const keep = { preserveScroll: true, preserveState: true } as const

export function ActionsDrawer({ actions, people }: { actions: GatheringAction[]; people: Person[] }) {
  const [open, setOpen] = useState(false)
  // Les actions qui existaient à l'ouverture du mode réunion.
  const before = useRef(new Set(actions.map((action) => action.id)))
  const added = actions.filter((action) => !before.current.has(action.id))
  const others = actions.filter((action) => before.current.has(action.id))
  const todo = actions.filter((action) => !action.done).length

  return (
    <section className={`gm-drawer${open ? ' is-open' : ''}`} aria-label="Actions du rassemblement">
      <button type="button" className="gm-drawer-bar" aria-expanded={open} aria-controls="gm-drawer-panel" onClick={() => setOpen(!open)}>
        <svg className="gm-drawer-chev" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" aria-hidden="true">
          <path d="m6 15 6-6 6 6" />
        </svg>
        <span className="gm-drawer-t">Actions du rassemblement</span>
        {todo > 0 && <span className="ui-pill-y">{todo} à faire</span>}
        {added.length > 0 && (
          <span className="gm-drawer-new">
            {added.length === 1 ? '1 ajoutée en réunion' : `${added.length} ajoutées en réunion`}
          </span>
        )}
        <span className="gm-drawer-hint">{open ? 'Replier' : 'Voir et gérer'}</span>
      </button>
      {open && (
        <div className="gm-drawer-panel" id="gm-drawer-panel">
          {actions.length === 0 ? (
            <p className="gm-muted">Aucune action pour l’instant. Ajoute-les depuis un point, dans la colonne de droite.</p>
          ) : (
            <>
              {added.length > 0 && <ActionGroup title="Ajoutées pendant la réunion" actions={added} people={people} />}
              {others.length > 0 && (
                <ActionGroup title={added.length > 0 ? 'Déjà là avant' : 'Toutes les actions'} actions={others} people={people} />
              )}
            </>
          )}
        </div>
      )}
    </section>
  )
}

function ActionGroup({ title, actions, people }: { title: string; actions: GatheringAction[]; people: Person[] }) {
  return (
    <div className="gm-drawer-group">
      <div className="gm-label">{title}</div>
      <ul className="gm-actions gm-drawer-list">
        {actions.map((action) => (
          <ActionRow key={action.id} action={action} people={people} />
        ))}
      </ul>
    </div>
  )
}

function ActionRow({ action, people }: { action: GatheringAction; people: Person[] }) {
  const [editing, setEditing] = useState(false)
  const [confirming, setConfirming] = useState(false)

  // « Supprimer » demande un second clic, sans boîte de dialogue ; l'envie
  // passe au bout de 4 secondes.
  useEffect(() => {
    if (!confirming) return
    const timer = window.setTimeout(() => setConfirming(false), 4000)
    return () => window.clearTimeout(timer)
  }, [confirming])

  if (editing) {
    return (
      <li>
        <ActionEditForm action={action} people={people} onDone={() => setEditing(false)} />
      </li>
    )
  }

  return (
    <li className={action.done ? 'is-done' : undefined}>
      <CheckButton
        done={action.done}
        onToggle={() => router.patch(action.urls.toggle, {}, keep)}
        label={action.done ? `Marquer « ${action.label} » à faire` : `Marquer « ${action.label} » comme réalisée`}
      />
      <div className="gm-action-m">
        <span className="gm-action-t">{action.label}</span>
        <span className="gm-action-who">
          {action.assignees.length > 0 ? (
            <>
              <AvatarStack people={action.assignees} small />
              {action.assignees.map((person) => person.name).join(', ')}
            </>
          ) : (
            'Personne n’est désigné'
          )}
        </span>
      </div>
      <div className="gm-drawer-act">
        <button type="button" className="ui-btn ui-btn-s gm-ghost" onClick={() => setEditing(true)}>
          Modifier
        </button>
        <button
          type="button"
          className={`ui-btn ui-btn-s gm-ghost${confirming ? ' is-danger' : ''}`}
          aria-label={confirming ? `Confirmer la suppression de « ${action.label} »` : `Supprimer « ${action.label} »`}
          onClick={() => (confirming ? router.delete(action.urls.update, keep) : setConfirming(true))}
        >
          {confirming ? 'Confirmer' : 'Supprimer'}
        </button>
      </div>
    </li>
  )
}

function ActionEditForm({ action, people, onDone }: { action: GatheringAction; people: Person[]; onDone: () => void }) {
  const [label, setLabel] = useState(action.label)
  const [humanIds, setHumanIds] = useState<number[]>(
    action.assignees.map((person) => person.id).filter((id): id is number => id !== null),
  )

  // Les personnes qui peuvent recevoir des actions, plus celles déjà désignées
  // (qu'on ne retire pas sans le vouloir).
  const choices = [
    ...people,
    ...action.assignees.filter((person) => person.id !== null && !people.some((other) => other.id === person.id)),
  ].sort((a, b) => a.name.localeCompare(b.name, 'fr'))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!label.trim()) return
    router.patch(
      action.urls.update,
      { gathering_action: { label: label.trim(), human_ids: humanIds } },
      { ...keep, onSuccess: onDone },
    )
  }

  return (
    <form className="gm-form gm-drawer-edit" onSubmit={submit}>
      <label className="gm-field">
        <span className="gm-label">Quoi</span>
        <input
          className="ui-input"
          value={label}
          onChange={(event) => setLabel(event.target.value)}
          onKeyDown={(event) => event.key === 'Escape' && onDone()}
          autoFocus
          required
        />
      </label>
      <PeoplePicker label="Qui" people={choices} selected={humanIds} onChange={setHumanIds} multiple />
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
