import type { ReactNode } from 'react'

import type { Family } from './family'

export type BadgeTone = 'neutral' | 'teal' | 'blue' | 'green' | 'yellow' | 'red' | Family

// Une ÉTIQUETTE (catégorie, origine, type : « Gîte », « Booking », un pôle).
// Pour un ÉTAT (confirmé, à faire, refusé…), c'est `Status` : une forme et un
// mot. Pour un séjour, un repas, une activité ou de l'argent, le ton est celui de
// sa famille (`stay`, `table`, `activity`, `money`). Les 42 helpers `*_badge` des vues Slim se ramènent à ces deux-là.
export function Badge({ tone = 'neutral', children }: { tone?: BadgeTone; children: ReactNode }) {
  const family = tone === 'stay' || tone === 'table' || tone === 'activity' || tone === 'money'
  return <span className={`ui-badge ${family ? `ui-fam-${tone}` : `ui-badge-${tone}`}`}>{children}</span>
}
