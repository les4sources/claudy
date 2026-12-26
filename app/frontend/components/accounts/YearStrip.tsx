import { Link } from '@inertiajs/react'
import type { MouseEvent } from 'react'

import { formatCents } from '../../utils/money'
import { STATUS_SHAPES, type StatusKind } from '../ui/glyphs'
import type { Strip, StripCell } from './types'

// LA FRISE DE L'ANNÉE (Michael, 2026-12-06) : une case par poste et par mois.
// « À régler » dit combien ; la frise dit quand. Le statut se lit par une forme
// et un mot, la couleur confirme ; le trait au pied d'une case est la part déjà
// réglée du mois. Une case qui porte quelque chose ouvre son détail.
export function YearStrip({ strip, onOpen }: { strip: Strip; onOpen: (url: string) => void }) {
  return (
    <section className="ui-card ui-ma-card" id="frise" aria-labelledby="frise-titre">
      <header className="ui-ma-h">
        <div>
          <h2 id="frise-titre">L’année {strip.year}, mois par mois</h2>
          <p>Clique sur un mois pour voir ce qui a été facturé, réglé et ce qu’il reste.</p>
        </div>
        <nav aria-label="Changer d’année">
          {strip.previous && <YearLink {...strip.previous} before />}
          {strip.next && <YearLink {...strip.next} />}
        </nav>
      </header>
      {strip.rows.length === 0 ? (
        <p className="ui-empty">Rien n’a été facturé à ce compte en {strip.year}.</p>
      ) : (
        <>
          <div className="ui-ma-scroll">
            <table className="ui-ma-strip">
              <caption className="ui-sr">Ce compte en {strip.year}, par poste et par mois</caption>
              <thead>
                <tr>
                  <th scope="col">
                    <span className="ui-sr">Poste</span>
                  </th>
                  {strip.months.map((month) => (
                    <th key={month.label} scope="col" aria-current={month.current ? 'date' : undefined}>
                      {month.label}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {strip.rows.map((row) => (
                  <tr key={row.flow}>
                    <th scope="row">{row.label}</th>
                    {row.cells.map((cell) => (
                      <td key={cell.month}>
                        <Cell cell={cell} poste={row.label} onOpen={onOpen} />
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <ul className="ui-ma-legend">
            {strip.legend.map((entry) => (
              <li key={entry.state}>
                <span className={`ui-ma-key is-${entry.state}`}>
                  <Shape kind={entry.shape} />
                </span>
                {entry.label}
              </li>
            ))}
          </ul>
        </>
      )}
    </section>
  )
}

function YearLink({ year, url, before = false }: { year: number; url: string; before?: boolean }) {
  return (
    <Link className="ui-btn ui-btn-g" href={url} only={['strip']} preserveState preserveScroll>
      {before ? `‹ ${year}` : `${year} ›`}
    </Link>
  )
}

function Cell({ cell, poste, onOpen }: { cell: StripCell; poste: string; onOpen: (url: string) => void }) {
  const remaining = cell.remainingCents !== null ? `, reste ${formatCents(cell.remainingCents)}` : ''
  const name = `${poste}, ${cell.month} : ${cell.label}${remaining}`
  const body = (
    <>
      <Shape kind={cell.shape} />
      {cell.amountCents !== null && <b>{shortEuros(cell.amountCents)}</b>}
      {cell.settledShare !== null && (
        <i>
          <i style={{ width: `${cell.settledShare}%` }} />
        </i>
      )}
    </>
  )
  const { url } = cell
  if (!url) {
    return (
      <span className={`ui-ma-cell is-${cell.state}`} role="img" aria-label={name} title={name}>
        {body}
      </span>
    )
  }
  const open = (event: MouseEvent) => {
    if (event.metaKey || event.ctrlKey || event.shiftKey) return
    event.preventDefault()
    onOpen(url)
  }
  return (
    <a className={`ui-ma-cell is-${cell.state}`} href={url} aria-label={name} title={name} onClick={open}>
      {body}
    </a>
  )
}

function Shape({ kind }: { kind: StatusKind }) {
  return <svg viewBox="0 0 12 12" width="12" height="12" aria-hidden="true" dangerouslySetInnerHTML={{ __html: STATUS_SHAPES[kind] }} />
}

// « 230 € » et pas « 230,00 € » : une case est étroite.
const shortEuros = (cents: number) => formatCents(cents).replace(/,00(?=\s)/, '')
