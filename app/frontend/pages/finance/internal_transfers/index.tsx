// Comptabilité › Banque › Virements internes (demande de Gaëlle, 2026-12-29) :
// ce qui reste ouvert au 580000, et chez qui. Rendu par
// `Finance::InternalTransfersController#index`.
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { Amount, type Detail, type DetailSource } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Button, Card, Disclosure, Empty, Money, Notice, PageHeader, Segmented, SelectionBar, Stat, Stats, Status, Table, type Column, type Segment } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Move = { id: number; label: string; dateLabel: string; place: string; cents: number; url: string }
type Lettering = { code: string; destroyUrl: string } | null
type Lead = { id: number; label: string; dateLabel: string; place: string; url: string; state: string }

export type Row = {
  id: number
  lineIds: number[]
  title: string
  dateLabel: string
  place: string
  state: string
  who: string | null
  url: string
  cents: number
  detail: Detail
  how: string | null
  others: Move[]
  initialCents: number
  lettering: Lettering
  previousUrl: string | null
  leads: Lead[]
}

type Matched = { id: number; how: string; cents: number; moves: Move[]; lettering: Lettering }
type Total = { cents: number; count: number; detail: Detail }

export type Props = {
  guide: GuideProps
  entities: Segment[]
  dates: Segment[]
  dateLabel: string
  screen: {
    codes: string[]
    balance: { cents: number; detail: DetailSource | null }
    totals: { cash: Total; out: Total; in: Total; carried: Total }
    cashRows: Row[]
    otherRows: Row[]
    carriedRows: Row[]
    matched: Matched[]
    matchedCount: number
  } | null
  pointUrl: string
}

const lines = (count: number) => (count === 0 ? 'Aucune ligne' : count === 1 ? '1 ligne' : `${count} lignes`)

function Undo({ lettering }: { lettering: NonNullable<Lettering> }) {
  return (
    <ActionButton
      href={lettering.destroyUrl}
      method="delete"
      small
      variant="ghost"
      confirm={{ title: `Défaire le pointage ${lettering.code} ?`, text: 'Claudy essaiera de nouveau de rapprocher ces lignes tout seul. Les écritures ne changent pas.', confirmLabel: 'Défaire' }}
    >
      Défaire
    </ActionButton>
  )
}

function Leads({ row }: { row: Row }) {
  if (row.previousUrl) return <a href={row.previousUrl}>Voir l’année d’avant</a>
  if (row.leads.length === 0) return <span className="ui-muted">Aucune ligne du même montant</span>
  return (
    <>
      {row.leads.map((lead) => (
        <div key={lead.id}>
          <a href={lead.url}>{lead.label}</a>
          <div className="ui-small ui-muted">{`${lead.dateLabel} · ${lead.place} · ${lead.state}`}</div>
        </div>
      ))}
    </>
  )
}

function OpenRows({ rows, chosen, toggle, byPerson = false }: { rows: Row[]; chosen: number[]; toggle: (id: number) => void; byPerson?: boolean }) {
  const columns: Column<Row>[] = [
    {
      key: 'pick',
      label: 'Choisir',
      hideLabel: true,
      mobile: 'bare',
      // Une ligne déjà pointée se défait d'abord.
      render: (row) =>
        !row.lettering && (
          <label className="ui-checkbox">
            <input type="checkbox" checked={chosen.includes(row.id)} onChange={() => toggle(row.id)} aria-label={`Choisir ${row.title}, ${formatCents(row.cents)}`} />
          </label>
        ),
    },
    { key: 'date', label: 'Date', mobile: 'line', render: (row) => <span className="ui-nowrap">{row.dateLabel}</span> },
    {
      key: 'title',
      label: 'Ce qui reste ouvert',
      mobile: 'title',
      render: (row) => (
        <>
          <a href={row.url}>{row.title}</a>
          <div className="ui-small ui-muted">{[row.state, row.place, !byPerson && row.who].filter(Boolean).join(' · ')}</div>
          {row.others.length > 0 && (
            <div className="ui-small ui-muted">
              {`${row.how} : ${formatCents(row.initialCents)} au départ, puis ${row.others.map((move) => `${formatCents(-move.cents)} le ${move.dateLabel}`).join(', ')}. `}
            </div>
          )}
          {row.lettering && <Undo lettering={row.lettering} />}
        </>
      ),
    },
    { key: 'leads', label: 'Piste', mobile: 'line', render: (row) => <Leads row={row} /> },
    { key: 'cents', label: 'Reste', align: 'right', mobile: 'aside', render: (row) => <Amount cents={row.cents} detail={row.detail} /> },
  ]
  const owed = (row: Row) => rows.filter((other) => other.who === row.who).reduce((sum, other) => sum + other.cents, 0)
  return (
    <Table columns={columns} rows={rows} rowKey={(row) => row.id} group={byPerson ? (row) => `${row.who ?? 'Personne nommée dans le libellé'} · ${formatCents(owed(row))}` : undefined} />
  )
}

function MatchedRows({ rows, count }: { rows: Matched[]; count: number }) {
  const columns: Column<Matched>[] = [
    {
      key: 'moves',
      label: 'Départ et arrivée',
      mobile: 'title',
      render: (row) =>
        row.moves.map((move) => (
          <div key={move.id}>
            <a href={move.url}>{move.label}</a> <span className="ui-small ui-muted">{`${move.dateLabel} · ${move.place}${row.moves.length > 2 ? ` · ${formatCents(move.cents)}` : ''}`}</span>
          </div>
        )),
    },
    {
      key: 'how',
      label: 'Rapproché par',
      mobile: 'line',
      render: (row) => (
        <>
          {row.how} {row.lettering && <Undo lettering={row.lettering} />}
        </>
      ),
    },
    { key: 'cents', label: 'Montant', align: 'right', mobile: 'aside', render: (row) => <Money cents={row.cents} /> },
  ]
  return (
    <Disclosure summary="Virements arrivés à bon port" count={count}>
      {count > rows.length && <p className="ui-small ui-muted">{`Les ${rows.length} plus récents.`}</p>}
      <Table columns={columns} rows={rows} rowKey={(row) => row.id} />
    </Disclosure>
  )
}

export default function Index({ guide, entities, dates, dateLabel, screen, pointUrl }: Props) {
  const [picked, setPicked] = useState<number[]>([])
  const toggle = (id: number) => setPicked((ids) => (ids.includes(id) ? ids.filter((other) => other !== id) : [...ids, id]))
  const all = screen ? [...screen.cashRows, ...screen.otherRows, ...screen.carriedRows] : []
  // Une ligne partie de l'écran n'est plus choisie.
  const chosen = all.filter((row) => picked.includes(row.id))
  const rest = chosen.reduce((sum, row) => sum + row.cents, 0)
  const bothWays = chosen.some((row) => row.cents > 0) && chosen.some((row) => row.cents < 0)

  return (
    <>
      <Head title="Virements internes" />
      <PageHeader dense title="Virements internes" phrase={`Au ${dateLabel} : l’argent parti d’un compte et pas encore arrivé sur l’autre.`} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div style={{ display: 'flex', gap: 12, flexWrap: 'wrap' }}>
          <Segmented label="Structure" items={entities} />
          <Segmented label="Date" items={dates} />
        </div>
        {(!screen || screen.codes.length === 0) && <Empty title="Pas de compte de virements internes">Le compte 580000 n’est pas au plan comptable.</Empty>}
        {screen && screen.codes.length > 0 && (
          <>
            <Stats label="En résumé">
              <Stat label={`Solde du ${screen.codes.join(', ')}`} value={<Amount cents={screen.balance.cents} detail={screen.balance.detail} />} sub="Zéro quand tout est arrivé" />
              <Stat label="Sorti de la caisse, pas revenu" value={<Amount cents={screen.totals.cash.cents} detail={screen.totals.cash.detail} />} sub={lines(screen.totals.cash.count)} />
              <Stat label="Autres départs sans arrivée" value={<Amount cents={screen.totals.out.cents} detail={screen.totals.out.detail} />} sub={lines(screen.totals.out.count)} />
              <Stat label="Arrivées sans départ" value={<Amount cents={screen.totals.in.cents} detail={screen.totals.in.detail} />} sub={lines(screen.totals.in.count)} />
              {screen.totals.carried.count > 0 && <Stat label="Reporté de l’année d’avant" value={<Amount cents={screen.totals.carried.cents} detail={screen.totals.carried.detail} />} sub={lines(screen.totals.carried.count)} />}
            </Stats>
            {all.length > 0 && screen.balance.cents === 0 && (
              <Notice tone="todo">Le solde est à zéro, mais des lignes ne se répondent pas : leurs montants se compensent par hasard, ou elles vont ensemble et il reste à les pointer.</Notice>
            )}
            {all.length === 0 && (
              <Empty title="Tout est arrivé">
                <Status kind="ok" label="Chaque virement interne a son retour" />
              </Empty>
            )}
            {screen.cashRows.length > 0 && (
              <Card title="À rendre à la caisse" sub="Les espèces sorties qui ne sont revenues ni en banque ni en caisse. La personne est lue dans le libellé ou l’IBAN." badge={lines(screen.cashRows.length)}>
                <OpenRows rows={screen.cashRows} chosen={picked} toggle={toggle} byPerson />
              </Card>
            )}
            {screen.otherRows.length > 0 && (
              <Card title="Les autres virements sans retour" sub="Banque, Stripe et écritures. Un montant négatif est arrivé sans qu’on trouve son départ." badge={lines(screen.otherRows.length)}>
                <OpenRows rows={screen.otherRows} chosen={picked} toggle={toggle} />
              </Card>
            )}
            {screen.carriedRows.length > 0 && (
              <Disclosure summary="Encore ouvert depuis l’année d’avant" count={screen.carriedRows.length} open={screen.carriedRows.length <= 3}>
                <OpenRows rows={screen.carriedRows} chosen={picked} toggle={toggle} />
              </Disclosure>
            )}
            {screen.matched.length > 0 && <MatchedRows rows={screen.matched} count={screen.matchedCount} />}
          </>
        )}
      </div>
      <SelectionBar items={chosen.map((row) => ({ id: row.id, label: `${row.title} · ${formatCents(row.cents)}` }))} onRemove={(id) => toggle(Number(id))} onClear={() => setPicked([])}>
        <span>{rest === 0 ? 'Le total fait zéro' : `Il restera ${formatCents(rest)}`}</span>
        {bothWays ? (
          <ActionButton href={pointUrl} data={{ line_ids: chosen.flatMap((row) => row.lineIds) }} variant="primary" small icon="check" onDone={() => setPicked([])}>
            Pointer ensemble
          </ActionButton>
        ) : (
          <Button variant="primary" small icon="check" disabled>
            Pointer ensemble
          </Button>
        )}
      </SelectionBar>
    </>
  )
}
