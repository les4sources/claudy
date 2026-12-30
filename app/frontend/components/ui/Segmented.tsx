import { Link } from '@inertiajs/react'

import { useCurrentInView } from './useCurrentInView'

export type Segment = { label: string; href: string; current?: boolean; count?: number; title?: string; disabled?: boolean }

// Pastilles de choix (`.ui-seg`) : une période, une vue, une structure. Chaque
// pastille est un lien : l'adresse garde le choix (on peut la partager, le
// bouton Précédent y revient). Visite Inertia qui garde l'état et le défilement.
// Trop large pour l'écran, la rangée défile de côté, le choix en cours en vue.
// Le filtre « Structure » prend cette forme partout (Michael, 2026-10-30).
// `disabled` : rien à voir là, la pastille se lit mais ne se clique pas.
// `dense` : plus basse, pour une longue rangée dans un en-tête (le saut de mois).
export function Segmented({ label, items, dense = false }: { label: string; items: Segment[]; dense?: boolean }) {
  const row = useCurrentInView(items.find((item) => item.current)?.href)
  if (items.length === 0) return null
  return (
    <nav className={dense ? 'ui-seg ui-ag-jump' : 'ui-seg'} aria-label={label} ref={row}>
      {items.map((item) =>
        item.disabled ? (
          <span key={item.href} className="ui-seg-i is-off" title={item.title} aria-disabled="true">
            {item.label}
          </span>
        ) : (
        <Link
          key={item.href}
          href={item.href}
          className="ui-seg-i"
          title={item.title}
          aria-current={item.current ? 'page' : undefined}
          preserveState
          preserveScroll
        >
          {item.label}
          {item.count !== undefined && <span className="ui-seg-n">{item.count}</span>}
        </Link>
        ),
      )}
    </nav>
  )
}
