// La courbe d'un solde : l'historique en trait plein, la projection en marches
// pointillées, « aujourd'hui » entre les deux, le point le plus bas en jaune.
// La géométrie vient de `Charts::BalanceLineComponent#to_props` (Rails), la même
// que sur les écrans Slim. Au survol, on suit le point le plus proche : sa
// date, son solde et les mouvements du jour.
import { useEffect, useRef, useState, type CSSProperties, type PointerEvent } from 'react'

type Point = {
  x: number
  y: number
  projected: boolean
  date: string
  balance: string
  negative: boolean
  movements: { label: string; amount: string; incoming: boolean }[]
  more: number
}

export type BalanceLineProps =
  | { empty: true; title: string; description: string }
  | {
      empty: false
      title: string
      description: string
      width: number
      height: number
      axis: number
      baseline: number
      zero: number | null
      todayX: number
      history: string | null
      projection: string | null
      grid: { y: number; label: string }[]
      months: { x: number; label: string }[]
      points: Point[]
      lowest: { x: number; y: number; label: string; below: boolean; anchor: 'middle' | 'end' } | null
    }

const GAP = 12
const MARGIN = 4

export function BalanceLine({ chart }: { chart: BalanceLineProps }) {
  const svg = useRef<SVGSVGElement>(null)
  const [at, setAt] = useState<Point | null>(null)

  // La bulle est posée sur la fenêtre : au défilement, elle ne suivrait pas.
  useEffect(() => {
    if (!at) return
    const hide = () => setAt(null)
    window.addEventListener('scroll', hide, { capture: true, passive: true })
    return () => window.removeEventListener('scroll', hide, { capture: true })
  }, [at])

  if (chart.empty) return <p className="ui-empty">{chart.description}</p>

  const { width, height, axis, baseline, lowest } = chart
  const track = (event: PointerEvent) => {
    const matrix = svg.current?.getScreenCTM()
    if (!matrix) return
    const x = new DOMPoint(event.clientX, 0).matrixTransform(matrix.inverse()).x
    setAt(nearest(chart.points, x))
  }

  return (
    <figure className="ui-line">
      <svg ref={svg} role="img" aria-label={chart.description} viewBox={`0 0 ${width} ${height}`} onPointerMove={track} onPointerLeave={() => setAt(null)}>
        <title>{chart.title}</title>
        {chart.grid.map((line) => (
          <g key={line.label + line.y}>
            <line className="ui-line-grid" x1={axis} y1={line.y} x2={width} y2={line.y} />
            <text x={axis - 8} y={line.y + 4} textAnchor="end">
              {line.label}
            </text>
          </g>
        ))}
        {chart.zero !== null && <line className="ui-line-zero" x1={axis} y1={chart.zero} x2={width} y2={chart.zero} />}
        {chart.months.map((month) => (
          <text key={month.x} x={month.x} y={baseline + 16} textAnchor="middle">
            {month.label}
          </text>
        ))}
        <line className="ui-line-today" x1={chart.todayX} y1={8} x2={chart.todayX} y2={baseline} />
        <text x={chart.todayX + 4} y={12}>
          aujourd’hui
        </text>
        {chart.history && <polyline className="ui-line-path" points={chart.history} />}
        {chart.projection && <polyline className="ui-line-path is-projected" points={chart.projection} />}
        {chart.points
          .filter((point) => point.projected)
          .map((point) => (
            <circle className="ui-line-step" key={point.x} cx={point.x} cy={point.y} r={3.5} />
          ))}
        {lowest && (
          <>
            <circle className="ui-line-low" cx={lowest.x} cy={lowest.y} r={6} />
            <text className="ui-line-low-t" x={lowest.x} y={lowest.below ? lowest.y + 22 : lowest.y - 12} textAnchor={lowest.anchor}>
              {lowest.label}
            </text>
          </>
        )}
        {at && (
          <g pointerEvents="none">
            <line className="ui-line-guide" x1={at.x} y1={8} x2={at.x} y2={baseline} />
            <circle className="ui-line-dot" cx={at.x} cy={at.y} r={5.5} />
          </g>
        )}
        {/* Toute la surface capte la souris, pas seulement les traits. */}
        <rect x={axis} y={0} width={width - axis} height={baseline} fill="transparent" />
      </svg>
      <figcaption className="ui-line-key">
        <span>
          <i /> Solde réel
        </span>
        <span>
          <i className="is-projected" /> Projection
        </span>
      </figcaption>
      {at && svg.current && <Bubble point={at} svg={svg.current} />}
    </figure>
  )
}

export function nearest(points: Point[], x: number): Point | null {
  return points.reduce<Point | null>((best, point) => (best === null || Math.abs(point.x - x) < Math.abs(best.x - x) ? point : best), null)
}

// Au-dessus du point s'il y a la place, en dessous sinon ; à sa droite, ou à sa
// gauche près du bord de la fenêtre.
function Bubble({ point, svg }: { point: Point; svg: SVGSVGElement }) {
  const matrix = svg.getScreenCTM()
  if (!matrix) return null
  const { x, y } = new DOMPoint(point.x, point.y).matrixTransform(matrix)
  const place: CSSProperties = {}
  if (x > window.innerWidth / 2) place.right = Math.max(window.innerWidth - x + GAP, MARGIN)
  else place.left = x + GAP
  if (y > window.innerHeight / 2) place.bottom = Math.max(window.innerHeight - y + GAP, MARGIN)
  else place.top = y + GAP

  return (
    <div className="ui-line-tip" style={place} aria-hidden="true">
      <span>{point.projected ? `${point.date} · projeté` : point.date}</span>
      <b className={point.negative ? 'is-neg' : undefined}>Solde : {point.balance}</b>
      {point.movements.length > 0 && (
        <ul>
          {point.movements.map((movement, index) => (
            <li key={index}>
              <span>{movement.label}</span>
              <span className={movement.incoming ? 'is-in' : 'is-out'}>{movement.amount}</span>
            </li>
          ))}
          {point.more > 0 && <li>{point.more === 1 ? 'et 1 autre' : `et ${point.more} autres`}</li>}
        </ul>
      )}
      {point.projected && point.movements.length === 0 && <span>Aucun mouvement attendu ce jour-là.</span>}
    </div>
  )
}
