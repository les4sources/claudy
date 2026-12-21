import { useEffect, useLayoutEffect, useRef, useState, type ReactNode, type RefObject } from 'react'
import { createPortal } from 'react-dom'

import { overlayHost } from './overlay'

// Une fenêtre accrochée à un élément (menu de colonne, choix d'une cellule) :
// en `position: fixed` dans <body> (ou dans la fenêtre qui la contient, voir
// `overlayHost`), pour ne jamais être coupée par un bloc qui défile (la grille
// d'un tableau). Sous l'élément, ou au-dessus s'il n'y a pas
// la place ; recalée au défilement. Se ferme au clic dehors et à Échap.
export function Popover({
  anchor,
  onClose,
  width = 280,
  label,
  children,
}: {
  anchor: RefObject<HTMLElement | null>
  onClose: () => void
  width?: number
  label?: string
  children: ReactNode
}) {
  const box = useRef<HTMLDivElement>(null)
  const [place, setPlace] = useState<{ top: number; left: number; maxHeight: number } | null>(null)
  const close = useRef(onClose)
  close.current = onClose

  useLayoutEffect(() => {
    const update = () => {
      const target = anchor.current?.getBoundingClientRect()
      if (!target) return
      const height = box.current?.offsetHeight ?? 320
      const below = window.innerHeight - target.bottom - 12
      const above = target.top - 12
      const up = below < Math.min(height, 320) && above > below
      const left = Math.max(8, Math.min(target.left, window.innerWidth - width - 8))
      setPlace({
        top: up ? Math.max(8, target.top - 4 - Math.min(height, above)) : target.bottom + 4,
        left,
        maxHeight: Math.max(160, up ? above : below),
      })
    }
    update()
    window.addEventListener('scroll', update, true)
    window.addEventListener('resize', update)
    return () => {
      window.removeEventListener('scroll', update, true)
      window.removeEventListener('resize', update)
    }
  }, [anchor, width])

  useEffect(() => {
    const outside = (event: MouseEvent) => {
      const target = event.target as Node
      if (box.current?.contains(target) || anchor.current?.contains(target)) return
      close.current()
    }
    const escape = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        // Échap ferme la fenêtre accrochée, pas le panneau qui la porte.
        event.preventDefault()
        event.stopPropagation()
        close.current()
      }
    }
    document.addEventListener('mousedown', outside)
    document.addEventListener('keydown', escape, true)
    return () => {
      document.removeEventListener('mousedown', outside)
      document.removeEventListener('keydown', escape, true)
    }
  }, [anchor])

  return createPortal(
    <div
      ref={box}
      className="ui-pop"
      role="dialog"
      aria-label={label}
      style={{
        width,
        top: place?.top ?? -9999,
        left: place?.left ?? -9999,
        maxHeight: place?.maxHeight,
      }}
    >
      {children}
    </div>,
    overlayHost(anchor.current),
  )
}
