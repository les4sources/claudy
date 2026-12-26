// Une action dans sa catégorie : cocher, noter les heures réelles, la passer au
// cycle suivant, l'archiver ; le reste dans le menu.
import { router } from '@inertiajs/react'
import { useState, type DragEvent, type FormEvent } from 'react'

import { hours } from '../../utils/hours'
import { keep, sendVisit } from '../../utils/visits'
import { ActionButton, Badge, Button, Check, CheckboxField, Confirm, Dialog, IconButton, Menu, type MenuItem } from '../ui'
import { ActionFields, actionParams, checkAction, type ActionData, type Choices } from './ActionFields'
import { Occurrences } from './Occurrences'
import { Deferred, Mark, hoursText } from './parts'
import type { LiveAction } from './types'

export type DragProps = {
  dragging: boolean
  onDragStart: () => void
  onDragEnd: () => void
  onDropBefore: () => void
}

export function ActionItem({
  action,
  readonly,
  nextCycle,
  newCycleUrl,
  choices,
  onMove,
  drag,
}: {
  action: LiveAction
  readonly: boolean
  nextCycle: string | null
  newCycleUrl: string
  choices: Choices
  // Rien quand elle est déjà au bout.
  onMove: { up?: () => void; down?: () => void }
  drag: DragProps
}) {
  const { url, label, completed, economic, copiedTo, occurrences, actualHours } = action
  const [over, setOver] = useState(false)
  const [editing, setEditing] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const [busy, setBusy] = useState(false)
  const patch = (gesture: string) => router.patch(`${url}/${gesture}`, {}, keep)
  const estimate = hoursText(action)

  const items: MenuItem[] = [
    { label: economic ? 'Remettre dans le budget d’heures' : 'Marquer comme activité économique', icon: 'wallet', onSelect: () => patch('toggle_economic') },
    ...(!completed && action.category.value !== 'reportee' ? [{ label: 'Mettre en attente', icon: 'clock' as const, onSelect: () => patch('defer') }] : []),
    ...(!nextCycle ? [{ label: 'Créer le cycle suivant', icon: 'cycle' as const, href: newCycleUrl }] : []),
    ...(onMove.up ? [{ label: 'Monter', onSelect: onMove.up }] : []),
    ...(onMove.down ? [{ label: 'Descendre', onSelect: onMove.down }] : []),
    { label: 'Supprimer', icon: 'trash', danger: true, onSelect: () => setDeleting(true) },
  ]

  const dropProps = readonly
    ? {}
    : {
        onDragOver: (event: DragEvent) => {
          event.preventDefault()
          setOver(true)
        },
        onDragLeave: () => setOver(false),
        onDrop: (event: DragEvent) => {
          event.preventDefault()
          event.stopPropagation()
          setOver(false)
          drag.onDropBefore()
        },
      }

  const classes = ['ui-todo', 'cy-action', completed && 'is-done', economic && 'is-economic', drag.dragging && 'is-dragging', over && 'is-over']
  return (
    <li className={classes.filter(Boolean).join(' ')} {...dropProps}>
      {!readonly && <Grip id={action.id} drag={drag} />}
      {occurrences > 1 ? (
        <Occurrences action={action} readonly={readonly} />
      ) : readonly ? (
        <Mark checked={completed} label={completed ? 'Faite' : 'Pas faite'} />
      ) : (
        <Check checked={completed} label={completed ? `Rouvrir « ${label} »` : `Marquer « ${label} » comme faite`} onToggle={() => sendVisit('patch', `${url}/toggle_completed`)} />
      )}
      <div className="ui-todo-m">
        <span className="ui-todo-t">{label}</span>
        <span className="ui-todo-s">
          {actualHours > 0 && <strong className="cy-real">{hours(actualHours)} réel</strong>}
          {estimate && <span>{actualHours > 0 ? `${estimate} estimé` : estimate}</span>}
          {action.team && <Badge>{action.team}</Badge>}
          {economic && <Badge tone="money">Économique</Badge>}
          <Deferred count={action.deferralCount} />
          {copiedTo && <Badge tone="blue">Copiée dans {copiedTo}</Badge>}
        </span>
      </div>
      {!readonly && (
        <div className="cy-act">
          {actualHours > 0 && (
            <button type="button" className="cy-hour" aria-label={`Retirer une heure réelle à « ${label} »`} title="Retirer une heure réelle" onClick={() => patch('remove_actual_hour')}>
              −1h
            </button>
          )}
          <button type="button" className="cy-hour" aria-label={`Ajouter une heure réelle à « ${label} »`} title="Ajouter une heure réelle" onClick={() => patch('add_actual_hour')}>
            +1h
          </button>
          <IconButton small icon="pencil" label="Modifier" onClick={() => setEditing(true)} />
          {(copiedTo || nextCycle) && (
            <ActionButton iconOnly small icon="copy" method="patch" href={`${url}/copy_next`}>
              {copiedTo ? `Retirer la copie du cycle suivant (${copiedTo})` : `Copier au cycle suivant (${nextCycle})`}
            </ActionButton>
          )}
          {nextCycle && !completed && (
            <ActionButton iconOnly small icon="next" method="patch" href={`${url}/defer_next`}>
              {`Passer au cycle suivant (${nextCycle})`}
            </ActionButton>
          )}
          <ActionButton iconOnly small icon="archive" method="patch" href={`${url}/archive`}>
            {completed ? 'Archiver (faite)' : 'Archiver sans la faire'}
          </ActionButton>
          <Menu label={`Plus de gestes pour « ${label} »`} items={items} />
        </div>
      )}
      <Dialog open={editing} onClose={() => setEditing(false)} title="Modifier l’action">
        {editing && <EditAction action={action} choices={choices} onClose={() => setEditing(false)} />}
      </Dialog>
      <Confirm
        open={deleting}
        title="Supprimer cette action ?"
        confirmLabel="Supprimer"
        danger
        busy={busy}
        onCancel={() => setDeleting(false)}
        onConfirm={() => {
          setBusy(true)
          router.delete(url, { ...keep, onFinish: () => setBusy(false) })
        }}
      >
        « {label} » disparaît du cycle et de son bilan. Pour garder une trace, archive-la plutôt.
      </Confirm>
    </li>
  )
}

function Grip({ id, drag }: { id: number; drag: DragProps }) {
  return (
    <span
      className="cy-grip"
      draggable
      title="Glisser pour déplacer l’action"
      aria-hidden="true"
      onDragStart={(event) => {
        event.dataTransfer.effectAllowed = 'move'
        event.dataTransfer.setData('text/plain', String(id))
        drag.onDragStart()
      }}
      onDragEnd={drag.onDragEnd}
    >
      <svg width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
        {[4, 10, 16].flatMap((y) => [7, 13].map((x) => <circle key={`${x}-${y}`} cx={x} cy={y} r="1.6" />))}
      </svg>
    </span>
  )
}

const typed = (value: number | null) => (value ? String(value).replace('.', ',') : '')

function EditAction({ action, choices, onClose }: { action: LiveAction; choices: Choices; onClose: () => void }) {
  const [data, setData] = useState<ActionData>({
    label: action.label,
    category: action.category.value,
    teamId: action.teamId,
    unitHours: typed(action.unitHours),
    occurrences: String(action.occurrences),
  })
  const [economic, setEconomic] = useState(action.economic)
  const [errors, setErrors] = useState<Partial<Record<keyof ActionData, string>>>({})
  const [busy, setBusy] = useState(false)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const found = checkAction(data)
    setErrors(found)
    if (Object.keys(found).length > 0) return
    setBusy(true)
    // Refusé, on garde la fenêtre et ce qui est tapé : le message dit pourquoi.
    sendVisit('patch', action.url, { cycle_action: { ...actionParams(data), economic } }).then(onClose, () => setBusy(false))
  }

  return (
    <form className="ui-form" onSubmit={submit} noValidate>
      <ActionFields
        data={data}
        errors={errors}
        choices={choices}
        set={(field, value) => {
          setData((current) => ({ ...current, [field]: value }))
          setErrors((current) => ({ ...current, [field]: undefined }))
        }}
      >
        <CheckboxField label="Activité économique" hint="Elle rapporte : ses heures ne mangent pas le budget du cycle." checked={economic} onChange={(event) => setEconomic(event.target.checked)} />
      </ActionFields>
      <div className="ui-quick-act">
        <Button type="submit" small variant="primary" loading={busy}>
          Enregistrer
        </Button>
        <Button small onClick={onClose}>
          Annuler
        </Button>
      </div>
    </form>
  )
}
