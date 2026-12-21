import { Link } from '@inertiajs/react'
import { useLayoutEffect, useRef } from 'react'

export type Segment = { label: string; href: string; current?: boolean; count?: number }

// Pastilles de choix (`.ui-seg`) : une période, une vue, une structure. Chaque
// pastille est un lien : l'adresse garde le choix (on peut la partager, le
// bouton Précédent y revient). Visite Inertia qui garde l'état et le défilement.
// Trop large pour l'écran, la rangée défile de côté, le choix en cours en vue.
// Le filtre « Structure » prend cette forme partout (Michael, 2026-10-30).
export function Segmented({ label, items }: { label: string; items: Segment[] }) {
  const row = useRef<HTMLElement>(null)
  const current = items.find((item) => item.current)?.href
  useLayoutEffect(() => {
    const box = row.current
    const item = box?.querySelector<HTMLElement>('[aria-current="page"]')
    if (box && item) box.scrollLeft = item.offsetLeft - (box.clientWidth - item.offsetWidth) / 2
  }, [current])
  return (
    <nav className="ui-seg" aria-label={label} ref={row}>
      {items.map((item) => (
        <Link
          key={item.href}
          href={item.href}
          className="ui-seg-i"
          aria-current={item.current ? 'page' : undefined}
          preserveState
          preserveScroll
        >
          {item.label}
          {item.count !== undefined && <span className="ui-seg-n">{item.count}</span>}
        </Link>
      ))}
    </nav>
  )
}
