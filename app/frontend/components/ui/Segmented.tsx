import { Link } from '@inertiajs/react'

export type Segment = { label: string; href: string; current?: boolean; count?: number }

// Pastilles de choix (`.ui-seg`) : une période, une vue, une structure. Chaque
// pastille est un lien : l'adresse garde le choix (on peut la partager, le
// bouton Précédent y revient). Visite Inertia qui garde l'état et le défilement.
// Le filtre « Structure » prend cette forme partout (Michael, 2026-10-30).
export function Segmented({ label, items }: { label: string; items: Segment[] }) {
  return (
    <nav className="ui-seg" aria-label={label}>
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
