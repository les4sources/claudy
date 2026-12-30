import { useEffect, useId, useLayoutEffect, useRef, useState, type KeyboardEvent, type ReactNode } from 'react'
import { createPortal } from 'react-dom'

import { Icon } from './Icon'
import { overlayHost } from './overlay'
import type { IconName } from './glyphs'

type Entry = { label: string; icon?: IconName; danger?: boolean; disabled?: boolean }

export type MenuItem =
  // Un geste, ou un lien vers une page (`href`).
  (Entry & { onSelect: () => void; href?: undefined }) | (Entry & { href: string; onSelect?: undefined }) | { heading: string }

// Petit menu « ⋯ » : un bouton, une liste d'actions. Se ferme au clic dehors,
// à Échap et après un choix. Les entrées `heading` titrent un groupe.
//
// Au clavier : Entrée, Espace ou ↓ l'ouvre sur la première entrée (↑ sur la
// dernière), les flèches, Début et Fin parcourent, une lettre va à l'entrée
// qui commence par elle, Échap rend le focus au bouton.
//
// La liste est posée en `fixed` dans un portail, comme la liste cherchable :
// en bas d'un tableau, elle s'ouvre vers le haut au lieu d'être coupée.
//
// `button` : le menu s'ouvre d'un vrai bouton (« Télécharger »), pas d'un « ⋯ ».
export function Menu({ label, items, button: look, children }: { label: string; items: MenuItem[]; button?: 'primary' | 'secondary'; children?: ReactNode }) {
  const [open, setOpen] = useState<false | 'first' | 'last'>(false)
  const button = useRef<HTMLButtonElement>(null)
  const list = useRef<HTMLDivElement>(null)
  const id = useId()

  const entries = () => Array.from(list.current?.querySelectorAll<HTMLElement>('[role="menuitem"]') ?? [])
  const close = () => {
    setOpen(false)
    button.current?.focus()
  }

  useLayoutEffect(() => {
    if (!open) return
    const place = () => placeMenu(button.current, list.current)
    place()
    const all = entries()
    all[open === 'last' ? all.length - 1 : 0]?.focus({ preventScroll: true })
    const follow = (event: Event) => {
      if (event.target !== list.current) place()
    }
    window.addEventListener('scroll', follow, { capture: true, passive: true })
    window.addEventListener('resize', place)
    return () => {
      window.removeEventListener('scroll', follow, { capture: true })
      window.removeEventListener('resize', place)
    }
  }, [open])

  useEffect(() => {
    if (!open) return
    const outside = (event: MouseEvent) => {
      const target = event.target as Node
      if (!button.current?.contains(target) && !list.current?.contains(target)) setOpen(false)
    }
    document.addEventListener('mousedown', outside)
    return () => document.removeEventListener('mousedown', outside)
  }, [open])

  const onListKey = (event: KeyboardEvent) => {
    const all = entries()
    const at = all.indexOf(document.activeElement as HTMLElement)
    const go = (rank: number) => all[(rank + all.length) % all.length]?.focus()
    if (event.key === 'ArrowDown') go(at + 1)
    else if (event.key === 'ArrowUp') go(at < 0 ? -1 : at - 1)
    else if (event.key === 'Home') go(0)
    else if (event.key === 'End') go(-1)
    else if (event.key === 'Escape') close()
    else if (event.key === 'Tab') return close()
    else if (event.key.length === 1 && event.key !== ' ' && !event.metaKey && !event.ctrlKey && !event.altKey) {
      const letter = event.key.toLocaleLowerCase('fr')
      const next = [...all.slice(at + 1), ...all.slice(0, at + 1)].find((entry) =>
        entry.textContent?.trim().toLocaleLowerCase('fr').startsWith(letter),
      )
      next?.focus()
    } else return
    // Échap ferme le menu, pas la fenêtre qui le porte.
    event.preventDefault()
    event.stopPropagation()
  }

  return (
    <div className="gm-menu">
      <button
        ref={button}
        type="button"
        className={look ? `ui-btn${look === 'primary' ? ' ui-btn-p' : ''}` : 'gm-ib'}
        aria-label={children ? undefined : label}
        title={children ? undefined : label}
        aria-haspopup="menu"
        aria-expanded={Boolean(open)}
        aria-controls={open ? id : undefined}
        onClick={() => setOpen(open ? false : 'first')}
        onKeyDown={(event) => {
          if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return
          event.preventDefault()
          setOpen(event.key === 'ArrowUp' ? 'last' : 'first')
        }}
      >
        {children ?? (
          <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
            <circle cx="5" cy="12" r="2" />
            <circle cx="12" cy="12" r="2" />
            <circle cx="19" cy="12" r="2" />
          </svg>
        )}
      </button>
      {open &&
        createPortal(
          <div ref={list} className="ui-menu-list" role="menu" id={id} aria-label={label} onKeyDown={onListKey}>
            {items.map((item, index) => {
              if ('heading' in item) {
                return (
                  <div key={index} className="gm-menu-h" role="presentation">
                    {item.heading}
                  </div>
                )
              }
              const className = `gm-menu-i${item.danger ? ' is-danger' : ''}`
              const content = (
                <>
                  {item.icon && <Icon name={item.icon} size={17} />}
                  {item.label}
                </>
              )
              if (item.href !== undefined && !item.disabled) {
                return (
                  <a key={index} role="menuitem" tabIndex={-1} className={className} href={item.href} onClick={() => setOpen(false)}>
                    {content}
                  </a>
                )
              }
              return (
                <button
                  key={index}
                  type="button"
                  role="menuitem"
                  tabIndex={-1}
                  className={className}
                  // `aria-disabled` : l'entrée se lit et se parcourt, sans agir.
                  aria-disabled={item.disabled || undefined}
                  onClick={() => {
                    if (item.disabled) return
                    // Le focus revient au bouton AVANT le geste : s'il ouvre
                    // une fenêtre, elle saura où le rendre en se fermant.
                    close()
                    item.onSelect?.()
                  }}
                >
                  {content}
                </button>
              )
            })}
          </div>,
          overlayHost(button.current),
        )}
    </div>
  )
}

// Sous le bouton, aligné à droite sur lui ; au-dessus si la place manque ;
// jamais hors de l'écran.
function placeMenu(button: HTMLElement | null, list: HTMLElement | null) {
  if (!button || !list) return
  const box = button.getBoundingClientRect()
  const margin = 8
  const gap = 4
  const below = window.innerHeight - box.bottom - gap - margin
  const above = box.top - gap - margin
  const upward = below < list.scrollHeight && above > below
  list.style.maxHeight = `${Math.max(upward ? above : below, 120)}px`
  const left = box.right - list.offsetWidth
  list.style.left = `${Math.max(margin, Math.min(left < margin ? box.left : left, window.innerWidth - margin - list.offsetWidth))}px`
  list.style.top = `${upward ? box.top - gap - list.offsetHeight : box.bottom + gap}px`
}
