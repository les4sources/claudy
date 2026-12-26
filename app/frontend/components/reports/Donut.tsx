// Ce que pèse chaque activité d'accueil dans l'année : un anneau, le total au
// centre, et la légende qui dit chaque part, absente comprise.
import { formatCents } from '../../utils/money'
import { ChartLegend, type LegendRow } from './ChartLegend'

const SIZE = 220
const RADIUS = 80
const LENGTH = 2 * Math.PI * RADIUS

export function Donut({ slices, year }: { slices: LegendRow[]; year: number }) {
  const totalCents = slices.reduce((total, slice) => total + slice.amountCents, 0)
  if (totalCents <= 0) {
    const missing = slices.filter((slice) => slice.note)
    return (
      <>
        <p className="ui-empty">Aucun chiffre d’affaires enregistré pour {year}.</p>
        {missing.length > 0 && <ChartLegend rows={missing} totalCents={0} />}
      </>
    )
  }

  let start = 0
  const drawn = slices.filter((slice) => slice.amountCents > 0)
  return (
    <figure className="rp-donut">
      <svg
        role="img"
        aria-label={`Chiffre d’affaires de l’accueil en ${year}, ${formatCents(totalCents)} : ${drawn.map((slice) => `${slice.label} ${formatCents(slice.amountCents)}`).join(', ')}.`}
        viewBox={`0 0 ${SIZE} ${SIZE}`}
      >
        <g transform={`rotate(-90 ${SIZE / 2} ${SIZE / 2})`}>
          {drawn.map((slice) => {
            const length = (LENGTH * slice.amountCents) / totalCents
            const offset = -start
            start += length
            return (
              <circle key={slice.label} cx={SIZE / 2} cy={SIZE / 2} r={RADIUS} stroke={slice.color} strokeDasharray={`${length} ${LENGTH}`} strokeDashoffset={offset}>
                <title>{`${slice.label} : ${formatCents(slice.amountCents)}`}</title>
              </circle>
            )
          })}
        </g>
        <text x={SIZE / 2} y={SIZE / 2 - 6} textAnchor="middle">
          Total {year}
        </text>
        <text className="rp-donut-t" x={SIZE / 2} y={SIZE / 2 + 15} textAnchor="middle">
          {formatCents(totalCents)}
        </text>
      </svg>
      <figcaption>
        <ChartLegend rows={slices} totalCents={totalCents} />
      </figcaption>
    </figure>
  )
}
