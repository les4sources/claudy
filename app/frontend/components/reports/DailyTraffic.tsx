// Le trafic du site jour par jour : les pages vues en clair, les visites en
// foncé par-dessus. Au survol, la date et les deux chiffres.
import { GRID_LINES, formatNumber, plural, roundCeiling } from './scale'

export type TrafficDay = { day: string; weekday: string; visits: number; pageviews: number }

const WIDTH = 960
const PLOT = 180
const TOP = 10
const AXIS = 44
const BASELINE = TOP + PLOT
const DATE_LABELS = 6

export function DailyTraffic({ days }: { days: TrafficDay[] }) {
  const pageviews = days.reduce((total, day) => total + day.pageviews, 0)
  if (pageviews === 0) return <p className="ui-empty">Aucune visite enregistrée sur cette période.</p>

  const ceiling = Math.max(GRID_LINES, Math.ceil(roundCeiling(Math.max(...days.map((day) => day.pageviews)))))
  const slot = (WIDTH - AXIS) / days.length
  const bar = Math.max(slot * 0.75, 1)
  const every = Math.max(Math.ceil(days.length / DATE_LABELS), 1)
  const scaled = (value: number) => (value * PLOT) / ceiling

  return (
    <figure className="rp-chart rp-traffic">
      <svg
        role="img"
        aria-label={`Trafic du ${days[0].day} au ${days[days.length - 1].day} : ${plural(days.reduce((total, day) => total + day.visits, 0), 'visite')} et ${plural(pageviews, 'page vue', 'pages vues')}.`}
        viewBox={`0 0 ${WIDTH} ${BASELINE + 22}`}
      >
        {Array.from({ length: GRID_LINES + 1 }, (_, index) => {
          const y = BASELINE - (PLOT * index) / GRID_LINES
          return (
            <g key={index}>
              <line x1={AXIS} y1={y} x2={WIDTH} y2={y} />
              <text x={AXIS - 6} y={y + 4} textAnchor="end">
                {formatNumber(Math.round((ceiling * index) / GRID_LINES))}
              </text>
            </g>
          )
        })}
        {days.map((day, index) => {
          const x = AXIS + index * slot + (slot - bar) / 2
          return (
            <g key={index}>
              <title>{`${day.weekday} ${day.day} : ${plural(day.visits, 'visite')}, ${plural(day.pageviews, 'page vue', 'pages vues')}`}</title>
              <rect className="is-views" x={x} y={BASELINE - scaled(day.pageviews)} width={bar} height={scaled(day.pageviews)} />
              <rect className="is-visits" x={x} y={BASELINE - scaled(day.visits)} width={bar} height={scaled(day.visits)} />
              {index % every === 0 && (
                <text x={Math.max(x + bar / 2, AXIS + 20)} y={BASELINE + 16} textAnchor="middle">
                  {day.day}
                </text>
              )}
            </g>
          )
        })}
      </svg>
      <figcaption className="rp-key">
        <span>
          <i className="is-visits" /> Visites
        </span>
        <span>
          <i className="is-views" /> Pages vues
        </span>
      </figcaption>
    </figure>
  )
}
