// Les revenus d'hébergement de l'année : une colonne par mois, un segment par
// lieu. Au survol d'un segment, son montant ; la légende porte les totaux.
import { formatCents } from '../../utils/money'
import { ChartLegend } from './ChartLegend'
import { GRID_LINES, roundCeiling, shortEuros } from './scale'

export type Serie = { label: string; color: string; monthlyCents: number[] }

const MONTHS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre']
const PLOT = 200
const TOP = 12
const AXIS = 60
const COLUMN = 60
const GAP = 14
const WIDTH = AXIS + 12 * COLUMN + 11 * GAP
const BASELINE = TOP + PLOT

const sum = (values: number[]) => values.reduce((total, value) => total + value, 0)

export function StackedBars({ series, year }: { series: Serie[]; year: number }) {
  const rows = series.map((serie) => ({ label: serie.label, color: serie.color, amountCents: sum(serie.monthlyCents) }))
  const totalCents = sum(rows.map((row) => row.amountCents))
  if (totalCents === 0) return <p className="ui-empty">Aucun revenu d’hébergement enregistré pour {year}.</p>

  const ceiling = roundCeiling(Math.max(...MONTHS.map((_, month) => sum(series.map((serie) => serie.monthlyCents[month])))))
  const summary = rows.filter((row) => row.amountCents > 0).map((row) => `${row.label} ${formatCents(row.amountCents)}`)

  return (
    <figure className="rp-chart">
      <div className="rp-chart-s">
        <svg role="img" aria-label={`Revenus d’hébergement de ${year}, ${formatCents(totalCents)} au total : ${summary.join(', ')}.`} viewBox={`0 0 ${WIDTH} ${BASELINE + 24}`}>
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
          {MONTHS.map((month, index) => {
            const x = AXIS + index * (COLUMN + GAP)
            let y = BASELINE
            return (
              <g key={month}>
                {series.map((serie) => {
                  const cents = serie.monthlyCents[index]
                  if (cents <= 0) return null
                  const height = (cents * PLOT) / ceiling
                  y -= height
                  return (
                    <rect key={serie.label} x={x} y={y} width={COLUMN} height={height} fill={serie.color}>
                      <title>{`${serie.label}, ${month} : ${formatCents(cents)}`}</title>
                    </rect>
                  )
                })}
                <text x={x + COLUMN / 2} y={BASELINE + 17} textAnchor="middle">
                  {month}
                </text>
              </g>
            )
          })}
        </svg>
      </div>
      <figcaption>
        <ChartLegend rows={rows} totalCents={totalCents} />
      </figcaption>
    </figure>
  )
}
