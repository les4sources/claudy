import type { ReactNode } from 'react'

export type BadgeTone = 'neutral' | 'teal' | 'blue' | 'green' | 'yellow' | 'red' | 'orange'

// Une ÉTIQUETTE (catégorie, origine, type : « Gîte », « Booking », un pôle).
// Pour un ÉTAT (confirmé, à faire, refusé…), c'est `Status` : une forme et un
// mot. Les 42 helpers `*_badge` des vues Slim se ramènent à ces deux-là.
export function Badge({ tone = 'neutral', children }: { tone?: BadgeTone; children: ReactNode }) {
  return <span className={`ui-badge ui-badge-${tone}`}>{children}</span>
}
