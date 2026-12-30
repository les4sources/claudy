import { Link } from '@inertiajs/react'
import type { ReactNode } from 'react'

import { useCurrentInView } from './useCurrentInView'

export type Tab = { label: string; href: string; current?: boolean; count?: number; fresh?: boolean }

// Onglets de PAGE (`.ui-tabs`) : les grandes parties d'un écran (Réglages de
// la Cuisine, onglets d'une fiche). Chaque onglet est une adresse : on peut
// la partager, Précédent y revient. Pour choisir une VUE ou un filtre dans
// une même liste, c'est `Segmented` (pastilles).
// `fresh` : il y a du nouveau derrière, dit par un point jaune (le compte, lui,
// reste le total).
// Remplace `kitchen/settings_tabs` et les onglets écrits à la main.
export function Tabs({ label, items, aside }: { label: string; items: Tab[]; aside?: ReactNode }) {
  const row = useCurrentInView(items.find((item) => item.current)?.href)
  return (
    <div className="ui-tabs-w">
      <nav className="ui-tabs" aria-label={label} ref={row}>
        {items.map((item) => (
          <Link
            key={item.href}
            href={item.href}
            className="ui-tab"
            aria-current={item.current ? 'page' : undefined}
            preserveScroll
          >
            {item.label}
            {item.count !== undefined && <span className="ui-tab-n">{item.count}</span>}
            {item.fresh && (
              <span className="ui-tab-new">
                <span className="ui-sr">, avec du nouveau</span>
              </span>
            )}
          </Link>
        ))}
      </nav>
      {aside && <div className="ui-tabs-a">{aside}</div>}
    </div>
  )
}
