// Reporting › Porteurs (Michael, 2026-12-17) : sur une année, ce qui est dû aux
// porteurs d'activité et ce qui leur a déjà été relevé et payé. Lecture seule ;
// rendu par `CarrierReportsController#show`, calcul dans `Reports::CarrierYear`.
import { Head, Link } from '@inertiajs/react'
import { Fragment, useState } from 'react'

import { Card, Empty, Icon, PageHeader, Status } from '../../components/ui'
import { euros, STATE_META, type ItemState } from './money'

export type Sums = {
  paidCents: number
  issuedCents: number
  draftCents: number
  pendingCents: number
  toConfirmCents: number
  toConfirmCount: number
  owedCents: number
  totalCents: number
  prestations: number
  missingFee: number
}

export type StatementLine = {
  id: number
  reference: string
  period: string
  state: 'draft' | 'issued' | 'paid'
  prestations: number
  yearCents: number
  totalCents: number
  remainingCents: number | null
  payee: string | null
  url: string | null
}

export type UnreportedItem = {
  id: number
  date: string | null
  label: string
  feeCents: number | null
  state: 'pending' | 'to_confirm'
}

export type Carrier = {
  id: number | null
  name: string
  payee: string | null
  sums: Sums
  statements: StatementLine[]
  unreported: UnreportedItem[]
}

export type Props = {
  year: number
  previousYear: number | null
  nextYear: number
  totals: Sums
  months: (Sums & { label: string })[]
  carriers: Carrier[]
  statementsUrl: string | null
  outcomesUrl: string | null
}

const BAR_STATES: ItemState[] = ['paid', 'issued', 'draft', 'pending', 'to_confirm']

function stateCents(sums: Sums, state: ItemState): number {
  switch (state) {
    case 'paid':
      return sums.paidCents
    case 'issued':
      return sums.issuedCents
    case 'draft':
      return sums.draftCents
    case 'pending':
      return sums.pendingCents
    case 'to_confirm':
      return sums.toConfirmCents
  }
}

// Une barre empilée par état ; `scale` = le plus grand total du tableau, pour
// que les barres se comparent entre elles.
function StackBar({ sums, scale }: { sums: Sums; scale: number }) {
  if (scale <= 0) return null
  return (
    <span className="ui-bar" style={{ display: 'flex', minWidth: 120 }} aria-hidden="true">
      {BAR_STATES.map((state) => {
        const value = stateCents(sums, state)
        if (value <= 0) return null
        return (
          <i
            key={state}
            title={`${STATE_META[state].label} : ${euros(value)}`}
            style={{ position: 'static', borderRadius: 0, width: `${(value * 100) / scale}%`, background: STATE_META[state].color }}
          />
        )
      })}
    </span>
  )
}

function Legend() {
  return (
    <p className="mt-3 flex flex-wrap gap-x-4 gap-y-1 text-[13px] text-[color:var(--ui-ink3)]">
      {BAR_STATES.map((state) => (
        <span key={state} className="inline-flex items-center gap-1.5">
          <span className="inline-block h-2.5 w-2.5 rounded-full" style={{ background: STATE_META[state].color }} />
          {STATE_META[state].label}
        </span>
      ))}
    </p>
  )
}

function Amount({ cents, strong = false }: { cents: number; strong?: boolean }) {
  if (cents === 0) return <span className="text-[color:var(--ui-ink3)]">—</span>
  return strong ? <b>{euros(cents)}</b> : <>{euros(cents)}</>
}

function CarrierDetail({ carrier }: { carrier: Carrier }) {
  return (
    <div className="grid gap-5 py-1 md:grid-cols-2">
      <div>
        <p className="ui-over">Relevés</p>
        {carrier.statements.length === 0 ? (
          <p className="mt-1 text-[13.5px] text-[color:var(--ui-ink3)]">Aucun relevé pour cette année.</p>
        ) : (
          <ul className="mt-1 space-y-2">
            {carrier.statements.map((statement) => (
              <li key={statement.id} className="flex flex-wrap items-baseline justify-between gap-x-3 gap-y-1 text-[14px]">
                <span>
                  {statement.url ? (
                    <a className="font-semibold underline-offset-2 hover:underline" href={statement.url}>
                      {statement.reference}
                    </a>
                  ) : (
                    <span className="font-semibold">{statement.reference}</span>
                  )}
                  <small className="block text-[13px] text-[color:var(--ui-ink3)]">
                    {statement.period}
                    {statement.payee && ` · via ${statement.payee}`}
                    {statement.yearCents !== statement.totalCents && ` · ${euros(statement.totalCents)} au total, dont ${euros(statement.yearCents)} cette année`}
                    {statement.remainingCents !== null &&
                      statement.remainingCents !== statement.totalCents &&
                      ` · reste ${euros(statement.remainingCents)} à payer`}
                  </small>
                </span>
                <span className="flex items-center gap-3">
                  <b>{euros(statement.yearCents)}</b>
                  <Status kind={STATE_META[statement.state].kind} label={STATE_META[statement.state].label} />
                </span>
              </li>
            ))}
          </ul>
        )}
      </div>
      <div>
        <p className="ui-over">Pas encore sur un relevé</p>
        {carrier.unreported.length === 0 ? (
          <p className="mt-1 text-[13.5px] text-[color:var(--ui-ink3)]">Tout ce qui a été tenu est relevé.</p>
        ) : (
          <ul className="mt-1 space-y-1.5">
            {carrier.unreported.map((item) => (
              <li key={item.id} className="flex flex-wrap items-baseline justify-between gap-x-3 text-[14px]">
                <span>
                  <span className="inline-block w-16 text-[13px] text-[color:var(--ui-ink3)]">{item.date}</span>
                  {item.label}
                </span>
                <span className="flex items-center gap-3">
                  {item.feeCents === null ? (
                    <span className="text-[13px] text-[color:var(--ui-warn-ink)]">sans montant</span>
                  ) : (
                    <b>{euros(item.feeCents)}</b>
                  )}
                  <Status kind={STATE_META[item.state].kind} label={STATE_META[item.state].label} />
                </span>
              </li>
            ))}
          </ul>
        )}
      </div>
    </div>
  )
}

export default function Show({ year, previousYear, nextYear, totals, months, carriers, statementsUrl, outcomesUrl }: Props) {
  const [open, setOpen] = useState<Set<string>>(() => new Set())
  const carrierScale = Math.max(0, ...carriers.map((c) => c.sums.totalCents + c.sums.toConfirmCents))
  const monthScale = Math.max(0, ...months.map((m) => m.totalCents + m.toConfirmCents))
  const reportedUnpaid = totals.issuedCents + totals.draftCents
  const empty = carriers.length === 0

  const toggle = (key: string) =>
    setOpen((current) => {
      const next = new Set(current)
      if (next.has(key)) next.delete(key)
      else next.add(key)
      return next
    })

  return (
    <>
      <Head title={`Porteurs ${year}`} />
      <PageHeader
        over="Reporting"
        title={`Porteurs d'activité · ${year}`}
        phrase={
          empty ? (
            `Aucune prestation de porteur en ${year}.`
          ) : (
            <>
              En {year}, {euros(totals.totalCents)} de rémunérations : {euros(totals.paidCents)} déjà payés,{' '}
              <mark className="ui-hl">{euros(totals.owedCents)} encore dus</mark>
              {totals.toConfirmCount > 0 && `, et ${totals.toConfirmCount} tenue${totals.toConfirmCount > 1 ? 's' : ''} à confirmer`}.
            </>
          )
        }
        actions={
          <nav className="ui-seg" aria-label="Année">
            {previousYear !== null && (
              <Link href={`?year=${previousYear}`} className="ui-seg-i">
                {previousYear}
              </Link>
            )}
            <span className="ui-seg-i" aria-current="page">
              {year}
            </span>
            <Link href={`?year=${nextYear}`} className="ui-seg-i">
              {nextYear}
            </Link>
          </nav>
        }
      />

      <div className="ui-stack">
        <div className="ui-acc-stats" style={{ marginBottom: 0 }}>
          <div className="ui-card ui-acc-stat">
            <span className="ui-acc-stat-l">Rémunérations {year}</span>
            <b>{euros(totals.totalCents)}</b>
            <span className="ui-acc-stat-s">
              {totals.prestations} prestation{totals.prestations > 1 ? 's' : ''} tenue{totals.prestations > 1 ? 's' : ''}
            </span>
          </div>
          <div className="ui-card ui-acc-stat">
            <span className="ui-acc-stat-l">Déjà payé</span>
            <b>{euros(totals.paidCents)}</b>
            <span className="ui-acc-stat-s">sur des relevés soldés</span>
          </div>
          <div className="ui-card ui-acc-stat">
            <span className="ui-acc-stat-l">Relevé, pas encore payé</span>
            <b>{euros(reportedUnpaid)}</b>
            <span className="ui-acc-stat-s">
              {totals.draftCents > 0 ? `dont ${euros(totals.draftCents)} en brouillon` : 'relevés émis, à virer'}
            </span>
          </div>
          <div className={`ui-card ui-acc-stat${totals.pendingCents > 0 ? ' is-warn' : ''}`}>
            <span className="ui-acc-stat-l">Pas encore relevé</span>
            <b>{euros(totals.pendingCents)}</b>
            <span className="ui-acc-stat-s">
              {totals.toConfirmCount > 0
                ? `+ ${euros(totals.toConfirmCents)} si les ${totals.toConfirmCount} tenues à confirmer ont eu lieu`
                : totals.missingFee > 0
                  ? `${totals.missingFee} prestation${totals.missingFee > 1 ? 's' : ''} sans montant`
                  : 'tenu, à mettre sur un relevé'}
            </span>
          </div>
        </div>

        <Card title="Par porteur" badge={carriers.length}>
          {empty ? (
            <Empty>Aucune prestation tenue, relevée ou à confirmer en {year}.</Empty>
          ) : (
            <>
              <div className="overflow-x-auto">
                <table className="ui-kt-table">
                  <thead>
                    <tr>
                      <th scope="col">Porteur</th>
                      <th scope="col" style={{ textAlign: 'right' }}>
                        Payé
                      </th>
                      <th scope="col" style={{ textAlign: 'right' }}>
                        Relevé, à payer
                      </th>
                      <th scope="col" style={{ textAlign: 'right' }}>
                        Pas relevé
                      </th>
                      <th scope="col" style={{ textAlign: 'right' }}>
                        Dû
                      </th>
                      <th scope="col" style={{ textAlign: 'right' }}>
                        Total
                      </th>
                      <th scope="col" className="ui-hide-m">
                        <span className="ui-sr">Répartition</span>
                      </th>
                    </tr>
                  </thead>
                  <tbody>
                    {carriers.map((carrier) => {
                      const key = String(carrier.id ?? carrier.name)
                      const expanded = open.has(key)
                      return (
                        <Fragment key={key}>
                          <tr>
                            <td>
                              <button
                                type="button"
                                className="inline-flex items-center gap-2 text-left font-semibold"
                                aria-expanded={expanded}
                                onClick={() => toggle(key)}
                              >
                                <span style={{ display: 'inline-flex', transform: expanded ? 'rotate(90deg)' : undefined, transition: 'transform .15s' }}>
                                  <Icon name="right" size={14} />
                                </span>
                                {carrier.name}
                              </button>
                              <small>
                                {carrier.sums.prestations} prestation{carrier.sums.prestations > 1 ? 's' : ''}
                                {carrier.payee && ` · payé via ${carrier.payee}`}
                                {carrier.sums.toConfirmCount > 0 && ` · ${carrier.sums.toConfirmCount} à confirmer`}
                              </small>
                            </td>
                            <td className="text-right tabular-nums">
                              <Amount cents={carrier.sums.paidCents} />
                            </td>
                            <td className="text-right tabular-nums">
                              <Amount cents={carrier.sums.issuedCents + carrier.sums.draftCents} />
                            </td>
                            <td className="text-right tabular-nums">
                              <Amount cents={carrier.sums.pendingCents} />
                            </td>
                            <td className="text-right tabular-nums">
                              <Amount cents={carrier.sums.owedCents} strong />
                            </td>
                            <td className="text-right tabular-nums">
                              <Amount cents={carrier.sums.totalCents} />
                            </td>
                            <td className="ui-hide-m" style={{ width: '22%' }}>
                              <StackBar sums={carrier.sums} scale={carrierScale} />
                            </td>
                          </tr>
                          {expanded && (
                            <tr>
                              <td colSpan={7} style={{ background: 'var(--ui-paper-2)' }}>
                                <CarrierDetail carrier={carrier} />
                              </td>
                            </tr>
                          )}
                        </Fragment>
                      )
                    })}
                  </tbody>
                  <tfoot>
                    <tr>
                      <td>
                        <b>Total</b>
                      </td>
                      <td className="text-right tabular-nums">
                        <Amount cents={totals.paidCents} strong />
                      </td>
                      <td className="text-right tabular-nums">
                        <Amount cents={reportedUnpaid} strong />
                      </td>
                      <td className="text-right tabular-nums">
                        <Amount cents={totals.pendingCents} strong />
                      </td>
                      <td className="text-right tabular-nums">
                        <Amount cents={totals.owedCents} strong />
                      </td>
                      <td className="text-right tabular-nums">
                        <Amount cents={totals.totalCents} strong />
                      </td>
                      <td className="ui-hide-m" />
                    </tr>
                  </tfoot>
                </table>
              </div>
              <Legend />
            </>
          )}
        </Card>

        {!empty && (
          <Card title="Mois par mois">
            <div className="overflow-x-auto">
              <table className="ui-kt-table">
                <thead>
                  <tr>
                    <th scope="col">Mois</th>
                    <th scope="col" style={{ textAlign: 'right' }}>
                      Payé
                    </th>
                    <th scope="col" style={{ textAlign: 'right' }}>
                      Relevé, à payer
                    </th>
                    <th scope="col" style={{ textAlign: 'right' }}>
                      Pas relevé
                    </th>
                    <th scope="col" style={{ textAlign: 'right' }}>
                      À confirmer
                    </th>
                    <th scope="col" style={{ textAlign: 'right' }}>
                      Total
                    </th>
                    <th scope="col" className="ui-hide-m">
                      <span className="ui-sr">Répartition</span>
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {months.map((month) => (
                    <tr key={month.label} className={month.totalCents + month.toConfirmCents === 0 ? 'is-muted' : undefined}>
                      <td>{month.label}</td>
                      <td className="text-right tabular-nums">
                        <Amount cents={month.paidCents} />
                      </td>
                      <td className="text-right tabular-nums">
                        <Amount cents={month.issuedCents + month.draftCents} />
                      </td>
                      <td className="text-right tabular-nums">
                        <Amount cents={month.pendingCents} />
                      </td>
                      <td className="text-right tabular-nums">
                        <Amount cents={month.toConfirmCents} />
                      </td>
                      <td className="text-right tabular-nums">
                        <Amount cents={month.totalCents} strong />
                      </td>
                      <td className="ui-hide-m" style={{ width: '22%' }}>
                        <StackBar sums={month} scale={monthScale} />
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <p className="mt-3 text-[13px] text-[color:var(--ui-ink3)]">
              Chaque prestation compte au mois où elle a eu lieu, quel que soit le relevé qui la porte. Le total ne compte pas les tenues à
              confirmer.
            </p>
          </Card>
        )}

        {(statementsUrl || outcomesUrl) && (
          <p className="flex flex-wrap gap-2">
            {statementsUrl && (
              <a className="ui-btn ui-btn-s" href={statementsUrl}>
                Générer et payer les relevés
              </a>
            )}
            {outcomesUrl && totals.toConfirmCount > 0 && (
              <a className="ui-btn ui-btn-s" href={outcomesUrl}>
                Confirmer les tenues
              </a>
            )}
          </p>
        )}
      </div>
    </>
  )
}
