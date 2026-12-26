// DETTES ET LITIGES : ce que la maison doit ou risque de devoir sans facture
// encodée, structure par structure. Rendu par `Finance::LiabilitiesController#index`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Badge, Card, Disclosure, Empty, Money, PageHeader, Status, Table, type BadgeTone, type Column } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Row = {
  id: number
  label: string
  kind: { tone: BadgeTone; label: string }
  sub: string | null
  notes: string | null
  claimedCents: number | null
  ranged: boolean
  lowCents: number | null
  highCents: number | null
  retainedCents: number
  remainingCents: number
  paidCents: number
  due: string | null
  url: string
}

type Group = { id: number; name: string; remainingCents: number; lowCents: number; highCents: number; rows: Row[] }
type Closed = { id: number; label: string; sub: string; retainedCents: number; url: string }

export type Props = { guide: GuideProps; groups: Group[]; closed: Closed[]; urls: { new: string; treasury: string } }

const range = (low: number | null, high: number | null) => `${low === null ? '?' : formatCents(low)} à ${high === null ? '?' : formatCents(high)}`

export default function Index({ guide, groups, closed, urls }: Props) {
  return (
    <>
      <Head title="Dettes et litiges" />
      <PageHeader
        dense
        title="Dettes et litiges"
        phrase="Ce qu’on doit sans facture pèse autant que ce qu’on doit avec."
        actions={
          <Link className="ui-btn ui-btn-p" href={urls.new}>
            Nouvelle dette ou litige
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <p className="ui-body">
          Le montant retenu sort de la <a href={urls.treasury}>trésorerie</a> à sa date probable (aujourd’hui sans date), en une fois ou par mensualités. Par
          défaut, on retient le haut de la fourchette. Rien n’est comptabilisé : la provision reste un geste du comptable à la clôture.
        </p>
        {groups.length === 0 && (
          <Empty title="Aucune dette ni aucun litige en cours">
            La taxe communale réclamée, un arriéré envers un fournisseur, un remboursement promis : tout ce qu’on doit et qui n’a pas (encore) de facture.
          </Empty>
        )}
        {groups.map((group) => (
          <Card
            key={group.id}
            title={group.name}
            badge={group.rows.length}
            sub={
              <>
                Reste à payer retenu : <strong>{formatCents(group.remainingCents)}</strong>
                {group.lowCents !== group.highCents && ` (fourchette de ${range(group.lowCents, group.highCents)})`}
              </>
            }
          >
            <Table caption={`Dettes et litiges de ${group.name}`} rows={group.rows} rowKey={(row) => row.id} columns={COLUMNS} />
          </Card>
        ))}
        {closed.length > 0 && (
          <Disclosure summary="Soldées ou abandonnées, elles ne pèsent plus" count={closed.length}>
            <Table caption="Dettes soldées ou abandonnées" rows={closed} rowKey={(row) => row.id} columns={CLOSED_COLUMNS} />
          </Disclosure>
        )}
      </div>
    </>
  )
}

const COLUMNS: Column<Row>[] = [
  {
    key: 'label',
    label: 'Dette',
    render: (row) => (
      <>
        <Link className="ui-row-t" href={row.url}>
          {row.label}
        </Link>{' '}
        <Badge tone={row.kind.tone}>{row.kind.label}</Badge>
        {row.sub && <small className="ui-xp-sub">{row.sub}</small>}
        {row.notes && <small className="ui-xp-sub">{row.notes}</small>}
      </>
    ),
  },
  { key: 'claimed', label: 'Réclamé', align: 'right', render: (row) => (row.claimedCents === null ? '—' : <Money cents={row.claimedCents} />) },
  { key: 'range', label: 'Fourchette', align: 'right', render: (row) => (row.ranged ? range(row.lowCents, row.highCents) : '—') },
  { key: 'retained', label: 'Retenu', align: 'right', render: (row) => <Money cents={row.retainedCents} /> },
  {
    key: 'remaining',
    label: 'Reste',
    align: 'right',
    mobile: 'aside',
    render: (row) => (
      <>
        <Money cents={row.remainingCents} strong />
        {row.paidCents > 0 && <small className="ui-xp-sub">{formatCents(row.paidCents)} déjà payés</small>}
      </>
    ),
  },
  { key: 'due', label: 'Quand', render: (row) => row.due ?? <Status kind="todo" label="Sans date, comptée aujourd’hui" /> },
]

const CLOSED_COLUMNS: Column<Closed>[] = [
  {
    key: 'label',
    label: 'Dette',
    render: (row) => (
      <>
        <Link className="ui-row-t" href={row.url}>
          {row.label}
        </Link>
        <small className="ui-xp-sub">{row.sub}</small>
      </>
    ),
  },
  { key: 'retained', label: 'Retenu', align: 'right', mobile: 'aside', render: (row) => <Money cents={row.retainedCents} /> },
]
