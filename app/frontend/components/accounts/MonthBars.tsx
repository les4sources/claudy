import type { CSSProperties } from 'react'

import { formatCents } from '../../utils/money'

export type MonthBar = { label: string; name: string; year: number; totalCents: number; parts: { label: string; color: string; amountCents: number }[] }

// LE RYTHME DES MOIS : une colonne par mois, chaque poste dans sa couleur, et la
// moyenne en pointillé. Le mois le plus chargé porte son montant ; les autres le
// disent au survol, et chaque colonne se lit en toutes lettres.
export function MonthBars({ months, averageCents }: { months: MonthBar[]; averageCents: number }) {
  const top = Math.max(1, ...months.map((month) => month.totalCents))
  // Au-delà d'un an, un nom de mois sur trois (puis sur six), sinon ils se touchent.
  const step = months.length <= 14 ? 1 : months.length <= 30 ? 3 : 6
  return (
    <div className="ui-ma-scroll">
      <div className="ui-ma-bars" style={{ '--n': months.length } as CSSProperties}>
        {averageCents > 0 && (
          <p className="ui-ma-avg" style={{ bottom: `calc(var(--foot) + (100% - var(--foot) - var(--head)) * ${averageCents / top})` }}>
            <span>moyenne {round(averageCents)}</span>
          </p>
        )}
        <ol>
          {months.map((month, index) => (
            <li key={month.label} title={describe(month)}>
              <span className="ui-sr">{describe(month)}</span>
              <span className="ui-ma-col" aria-hidden="true">
                {month.totalCents === top && <b>{round(month.totalCents)}</b>}
                {month.parts.map((part) => (
                  <i key={part.label} style={{ height: `${(part.amountCents / top) * 100}%`, background: part.color }} />
                ))}
              </span>
              <span className="ui-ma-tick" aria-hidden="true">
                {index % step === 0 && month.name}
                {(index === 0 || month.name === 'janvier') && <small>{month.year}</small>}
              </span>
            </li>
          ))}
        </ol>
      </div>
    </div>
  )
}

const round = (cents: number) => formatCents(Math.round(cents / 100) * 100).replace(/,00(?=\s)/, '')

const describe = (month: MonthBar) =>
  month.totalCents === 0
    ? `${month.label} : rien`
    : `${month.label} : ${formatCents(month.totalCents)} (${month.parts.map((part) => `${part.label} ${formatCents(part.amountCents)}`).join(', ')})`
