// La saison du pôle : pour chaque mois, ses produits à côté de ses charges.
import { formatEuros } from '../../utils/money'
import { GRID_LINES, roundCeiling, shortEuros } from '../reports/scale'
import type { Totals } from './types'

const MONTHS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre']
const SERIES = [
  { key: 'revenueCents', label: 'Produits', color: 'var(--ui-teal-soft)' },
  { key: 'expenseCents', label: 'Charges', color: '#d08a63' },
] as const
const PLOT = 150
const TOP = 12
const AXIS = 60
const BAR = 26
const GAP = 24
const COLUMN = 2 * BAR + 2
const WIDTH = AXIS + 12 * COLUMN + 11 * GAP
const BASELINE = TOP + PLOT

export function MonthBars({ months, year }: { months: Totals[]; year: number }) {
  const ceiling = roundCeiling(Math.max(...months.flatMap((month) => [month.revenueCents, month.expenseCents])))
  return (
    <figure className="rp-chart">
      <div className="rp-chart-s">
        <svg role="img" aria-label={`Produits et charges du pôle mois par mois en ${year}.`} viewBox={`0 0 ${WIDTH} ${BASELINE + 24}`}>
          {Array.from({ length: GRID_LINES + 1 }, (_, index) => {
            const y = BASELINE - (PLOT * index) / GRID_LINES
            return (
              <g key={index}>
                <line x1={AXIS} y1={y} x2={WIDTH} y2={y} />
                <text x={AXIS - 8} y={y + 4} textAnchor="end">
                  {shortEuros((ceiling * index) / GRID_LINES)}
                </text>
              </g>
            )
          })}
          {MONTHS.map((name, index) => {
            const x = AXIS + index * (COLUMN + GAP)
            return (
              <g key={name}>
                {SERIES.map(({ key, label, color }, position) => {
                  const cents = months[index][key]
                  // Une contre-passation peut rendre un mois négatif : rien à dessiner.
                  if (cents <= 0) return null
                  const height = (cents * PLOT) / ceiling
                  return (
                    <rect key={key} x={x + position * (BAR + 2)} y={BASELINE - height} width={BAR} height={height} fill={color}>
                      <title>{`${label}, ${name} : ${formatEuros(cents)}`}</title>
                    </rect>
                  )
                })}
                <text x={x + COLUMN / 2} y={BASELINE + 17} textAnchor="middle">
                  {name}
                </text>
              </g>
            )
          })}
        </svg>
      </div>
      <figcaption className="ui-team-legend">
        {SERIES.map(({ key, label, color }) => (
          <span key={key}>
            <i className="ui-swatch" style={{ background: color }} aria-hidden="true" />
            {label}
          </span>
        ))}
      </figcaption>
    </figure>
  )
}
