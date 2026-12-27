import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from 'react'

import { Icon } from '../ui'
import { overflowing } from './fit'
import { ShellLink } from './ShellLink'
import type { SubnavBar, SubnavEntry, SubnavLink } from './types'

// Les barres d'une section (Michael 2026-10-24) : UNE ligne chacune, sans barre
// de défilement. Ce qui ne tient pas passe, depuis la fin, dans « Plus » ; un
// menu y passe avec son titre et ses entrées.
export function Subnavs({ bars }: { bars: SubnavBar[] }) {
  return (
    <div className="ui-subnavs">
      {bars.map((bar) => (
        <Bar key={bar.id} bar={bar} />
      ))}
    </div>
  )
}

const GAP = 2

function Bar({ bar }: { bar: SubnavBar }) {
  const list = useRef<HTMLUListElement>(null)
  const [hidden, setHidden] = useState<number[]>([])
  const signature = bar.entries.map((entry) => `${entry.label}${entry.count ?? ''}${entry.current ? '*' : ''}`).join('|')

  useLayoutEffect(() => {
    const ul = list.current
    if (!ul) return
    const fit = () => setHidden((before) => {
      const after = measure(ul)
      return after.join() === before.join() ? before : after
    })
    fit()
    // Les polices arrivent après : les libellés changent de largeur.
    void document.fonts?.ready.then(fit)
    if (typeof ResizeObserver === 'undefined') return
    const observer = new ResizeObserver(fit)
    observer.observe(ul)
    return () => observer.disconnect()
  }, [signature])

  const folded = hidden.map((index) => bar.entries[index])
  return (
    <nav id={`subnav-${bar.id}`} aria-label={bar.label}>
      <ul ref={list}>
        {bar.entries.map((entry, index) => (
          <li key={entry.label} hidden={hidden.includes(index)} data-current={entry.current || undefined} className={entry.aside ? 'is-aside' : undefined}>
            {entry.entries ? (
              <Drop label={entry.label} icon={entry.icon} count={entry.count} current={entry.current} toRight={Boolean(entry.icon)}>
                {(close) => <Links links={entry.entries} onPick={close} hints />}
              </Drop>
            ) : (
              <ShellLink href={entry.path} aria-current={entry.current ? 'page' : undefined} title={entry.hint ?? undefined}>
                <Name entry={entry} />
              </ShellLink>
            )}
          </li>
        ))}
        <li className="ui-subnav-more" data-more="" hidden={folded.length === 0}>
          <Drop label="Plus" current={false} toRight>
            {(close) =>
              folded.map((entry) =>
                entry.entries ? (
                  <div key={entry.label} role="group" aria-label={entry.label}>
                    <p>{entry.label}</p>
                    <Links links={entry.entries} onPick={close} />
                  </div>
                ) : (
                  <Links key={entry.label} links={[entry]} onPick={close} />
                ),
              )
            }
          </Drop>
        </li>
      </ul>
    </nav>
  )
}

// Tout est montré le temps de mesurer, puis remis comme React l'a laissé.
function measure(ul: HTMLUListElement): number[] {
  if (ul.clientWidth === 0) return []
  const all = [...ul.children] as HTMLElement[]
  const before = all.map((li) => li.hidden)
  all.forEach((li) => (li.hidden = false))
  const widths = all.map((li) => li.getBoundingClientRect().width)
  all.forEach((li, index) => (li.hidden = before[index]))
  const more = widths.pop() ?? 0
  return overflowing({ widths, more, room: ul.clientWidth, gap: GAP, current: all.findIndex((li) => 'current' in li.dataset) })
}

function Name({ entry }: { entry: Pick<SubnavEntry, 'label' | 'icon' | 'count'> }) {
  return (
    <>
      {entry.icon ? (
        <>
          <Icon name={entry.icon} size={18} />
          <span className="ui-sr">{entry.label}</span>
        </>
      ) : (
        entry.label
      )}
      <Waiting value={entry.count} />
    </>
  )
}

function Waiting({ value }: { value?: number | null }) {
  if (!value) return null
  return (
    <span className="ui-subnav-n" aria-label={`${value} en attente`}>
      {value}
    </span>
  )
}

function Links({ links, onPick, hints = false }: { links: SubnavLink[]; onPick: () => void; hints?: boolean }) {
  return links.map((link) => (
    <ShellLink key={link.path} href={link.path} aria-current={link.current ? 'page' : undefined} onClick={onPick}>
      <span>
        {link.label}
        <Waiting value={link.count} />
      </span>
      {hints && link.hint && <small>{link.hint}</small>}
    </ShellLink>
  ))
}

// Un bouton et son panneau de liens. Se ferme au choix, au clic à côté, à Échap
// et quand le focus en sort.
function Drop({
  label,
  icon,
  count,
  current,
  toRight = false,
  children,
}: {
  label: string
  icon?: SubnavEntry['icon']
  count?: number | null
  current: boolean
  toRight?: boolean
  children: (close: () => void) => ReactNode
}) {
  const [open, setOpen] = useState(false)
  const root = useRef<HTMLDivElement>(null)
  const button = useRef<HTMLButtonElement>(null)
  const close = () => setOpen(false)

  useEffect(() => {
    if (!open) return
    const outside = (event: globalThis.MouseEvent) => {
      if (!root.current?.contains(event.target as Node)) setOpen(false)
    }
    document.addEventListener('mousedown', outside)
    return () => document.removeEventListener('mousedown', outside)
  }, [open])

  return (
    <div
      ref={root}
      className="ui-subnav-drop"
      onBlur={(event) => {
        if (event.relatedTarget && !root.current?.contains(event.relatedTarget as Node)) close()
      }}
      onKeyDown={(event) => {
        if (event.key !== 'Escape' || !open) return
        event.stopPropagation()
        close()
        button.current?.focus()
      }}
    >
      <button ref={button} type="button" aria-expanded={open} data-current={current || undefined} title={icon && label} onClick={() => setOpen(!open)}>
        <Name entry={{ label, icon, count }} />
        <Icon name="down" size={14} />
      </button>
      {open && <div className={`ui-subnav-menu${toRight ? ' is-right' : ''}`}>{children(close)}</div>}
    </div>
  )
}
