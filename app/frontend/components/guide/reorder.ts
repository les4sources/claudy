// Ranger une liste du Guide (sections, chapitres) : on glisse la poignée sur la
// place voulue, ou on la déplace aux flèches du clavier.
import { useState, type DragEvent, type KeyboardEvent } from 'react'

import { sendVisit } from '../../utils/visits'

// `moved` prend la place de `target` ; les autres se décalent.
export function takePlace(ids: number[], moved: number, target: number): number[] {
  const place = ids.indexOf(target)
  const others = ids.filter((id) => id !== moved)
  others.splice(place, 0, moved)
  return others
}

const STEPS: Record<string, number> = { ArrowUp: -1, ArrowLeft: -1, ArrowDown: 1, ArrowRight: 1 }

export function useReorder(ids: number[], url: string) {
  const [dragged, setDragged] = useState<number | null>(null)
  const [over, setOver] = useState<number | null>(null)

  const move = (moved: number, target: number | undefined) => {
    if (target === undefined || moved === target) return
    // Refusé ou coupé : l'ordre reste celui du serveur, `Flash` dit pourquoi.
    void sendVisit('patch', url, { ids: takePlace(ids, moved, target) }).catch(() => {})
  }

  return {
    // Sur la poignée.
    grip: (id: number) => ({
      draggable: true,
      onDragStart: (event: DragEvent<HTMLElement>) => {
        event.dataTransfer.effectAllowed = 'move'
        event.dataTransfer.setData('text/plain', String(id))
        const item = event.currentTarget.closest('[data-place]')
        if (item) event.dataTransfer.setDragImage(item, 16, 16)
        setDragged(id)
      },
      onDragEnd: () => {
        setDragged(null)
        setOver(null)
      },
      onKeyDown: (event: KeyboardEvent) => {
        const step = STEPS[event.key]
        if (!step) return
        event.preventDefault()
        move(id, ids[ids.indexOf(id) + step])
      },
    }),
    // Sur l'élément qui se déplace.
    place: (id: number) => ({
      'data-place': dragged === id ? 'dragged' : over === id ? 'over' : '',
      onDragOver: (event: DragEvent) => {
        if (dragged === null) return
        event.preventDefault()
        setOver(id)
      },
      onDrop: (event: DragEvent) => {
        if (dragged === null) return
        event.preventDefault()
        move(dragged, id)
        setDragged(null)
        setOver(null)
      },
    }),
  }
}

export type Reorder = ReturnType<typeof useReorder>
