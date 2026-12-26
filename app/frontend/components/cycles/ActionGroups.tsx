// Les actions rangées par catégorie. On les glisse dans l'ordre voulu, ou d'une
// catégorie à l'autre.
import { router } from '@inertiajs/react'
import { useState, type DragEvent } from 'react'

import { hours } from '../../utils/hours'
import { keep } from '../../utils/visits'
import { reorderIds } from '../gatherings/progress'
import { ActionButton } from '../ui'
import type { Choices } from './ActionFields'
import { ActionItem } from './ActionItem'
import { plural } from './parts'
import type { LiveAction } from './types'

export type Group = { category: string; label: string; hint: string | null; actions: LiveAction[] }

export function ActionGroups({
  groups,
  readonly,
  humanId,
  cycleId,
  nextCycle,
  choices,
  urls,
}: {
  groups: Group[]
  readonly: boolean
  humanId: number
  cycleId: number
  nextCycle: string | null
  choices: Choices
  urls: { reorder: string; archiveCompleted: string; newCycle: string }
}) {
  const [dragged, setDragged] = useState<number | null>(null)

  const save = (group: Group, ids: number[]) => router.patch(urls.reorder, { human_id: humanId, category: group.category, ids }, keep)

  // Pose l'action glissée avant `beforeId`, ou en fin de catégorie.
  const drop = (group: Group, beforeId: number | null) => {
    setDragged(null)
    if (dragged === null || dragged === beforeId) return
    save(group, reorderIds(group.actions.map((action) => action.id), dragged, beforeId))
  }

  const move = (group: Group, index: number, direction: -1 | 1) => {
    const ids = group.actions.map((action) => action.id)
    const [id] = ids.splice(index, 1)
    ids.splice(index + direction, 0, id)
    save(group, ids)
  }

  return (
    <>
      {groups
        .filter((group) => !readonly || group.actions.length > 0)
        .map((group) => {
          const { category, label, hint, actions } = group
          const waiting = actions.filter((action) => !action.completed)
          const checked = actions.length - waiting.length
          const total = waiting.reduce((sum, action) => sum + action.hours, 0)
          const zone = readonly
            ? {}
            : {
                onDragOver: (event: DragEvent) => event.preventDefault(),
                onDrop: (event: DragEvent) => {
                  event.preventDefault()
                  drop(group, null)
                },
              }
          return (
            <section key={category} className={`ui-card ui-list cy-group${dragged !== null ? ' is-target' : ''}${actions.length === 0 ? ' is-empty' : ''}`} aria-labelledby={`cat-${category}`} {...zone}>
              <header className="ui-list-h">
                <h2 className="ui-h2" id={`cat-${category}`}>
                  {label}
                  {hint && <small>{hint}</small>}
                </h2>
                {actions.length === 0 && <p className="cy-empty">{dragged !== null ? 'Dépose l’action ici' : 'Rien pour l’instant'}</p>}
                {waiting.length > 0 && (
                  <span className="ui-list-n">
                    {plural(waiting.length, 'action')}
                    {total > 0 && ` · ${hours(total)}`}
                  </span>
                )}
                {checked > 0 && !readonly && (
                  <ActionButton
                    small
                    variant="ghost"
                    icon="archive"
                    method="patch"
                    href={urls.archiveCompleted}
                    data={{ human_id: humanId, cycle_id: cycleId, category }}
                    confirm={{
                      title: `Archiver ${plural(checked, 'action cochée', 'actions cochées')} ?`,
                      text: checked > 1 ? 'Elles restent lisibles, barrées, dans « Déjà tranchées dans ce cycle ».' : 'Elle reste lisible, barrée, dans « Déjà tranchées dans ce cycle ».',
                      confirmLabel: 'Archiver',
                    }}
                  >
                    Archiver {plural(checked, 'cochée')}
                  </ActionButton>
                )}
              </header>
              {actions.length > 0 && (
                <ul className="ui-todos cy-actions">
                  {actions.map((action, index) => (
                    <ActionItem
                      key={action.id}
                      action={action}
                      readonly={readonly}
                      nextCycle={nextCycle}
                      newCycleUrl={urls.newCycle}
                      choices={choices}
                      onMove={{
                        up: index > 0 ? () => move(group, index, -1) : undefined,
                        down: index < actions.length - 1 ? () => move(group, index, 1) : undefined,
                      }}
                      drag={{
                        dragging: dragged === action.id,
                        onDragStart: () => setDragged(action.id),
                        onDragEnd: () => setDragged(null),
                        onDropBefore: () => drop(group, action.id),
                      }}
                    />
                  ))}
                </ul>
              )}
            </section>
          )
        })}
    </>
  )
}
