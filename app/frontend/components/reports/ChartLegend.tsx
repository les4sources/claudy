import { Money } from '../ui'
import { shareOf } from './scale'

export type LegendRow = { label: string; color: string; amountCents: number; note?: string | null }

// La légende d'un graphe porte TOUS ses chiffres : une part qu'on n'a pas pu
// lire y reste, avec la raison, sinon elle passerait pour une part qui
// n'existe pas.
export function ChartLegend({ rows, totalCents }: { rows: LegendRow[]; totalCents: number }) {
  return (
    <ul className="rp-legend">
      {rows.map((row) => (
        <li key={row.label}>
          <span className="ui-swatch" style={{ background: row.color }} aria-hidden="true" />
          <span className="rp-legend-l">
            {row.label}
            {row.note && <small>{row.note}</small>}
          </span>
          <Money cents={row.amountCents} />
          <span className="rp-legend-s">{shareOf(row.amountCents, totalCents)}</span>
        </li>
      ))}
    </ul>
  )
}
