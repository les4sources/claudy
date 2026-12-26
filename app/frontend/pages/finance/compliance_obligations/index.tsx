// LES RÈGLES DE L'ÉCHÉANCIER, structure par structure. Rendu par
// `Finance::ComplianceObligationsController#index`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Badge, Card, Empty, PageHeader, Status, Table, type Column } from '../../../components/ui'

type Row = {
  id: number
  title: string
  active: boolean
  payment: boolean
  frequency: string
  reminders: string
  url: string
  next: { label: string; late: boolean; url: string } | null
}

export type Props = { guide: GuideProps; groups: { id: number; name: string; rows: Row[] }[]; urls: { deadlines: string; new: string } }

export default function Index({ guide, groups, urls }: Props) {
  return (
    <>
      <Head title="Obligations" />
      <PageHeader
        dense
        crumbs={[{ label: 'Échéancier', href: urls.deadlines }, { label: 'Obligations' }]}
        title="Obligations"
        phrase="Une obligation s’écrit une fois ; ses échéances se génèrent sur les douze prochains mois."
        actions={
          <Link className="ui-btn ui-btn-p" href={urls.new}>
            Nouvelle obligation
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {groups.length === 0 && <Empty title="Aucune obligation">Décris-en une, « la TVA de la SRL, chaque trimestre » : ses échéances suivront.</Empty>}
        {groups.map((group) => (
          <Card key={group.id} title={group.name} badge={group.rows.length}>
            <Table caption={`Obligations de ${group.name}`} rows={group.rows} rowKey={(row) => row.id} columns={COLUMNS} />
          </Card>
        ))}
      </div>
    </>
  )
}

const COLUMNS: Column<Row>[] = [
  {
    key: 'title',
    label: 'Obligation',
    render: (row) => (
      <>
        <Link className="ui-row-t" href={row.url}>
          {row.title}
        </Link>{' '}
        {row.payment && <Badge tone="blue">Paiement</Badge>}
        {!row.active && (
          <div>
            <Status kind="off" label="Désactivée" />
          </div>
        )}
      </>
    ),
  },
  { key: 'frequency', label: 'Rythme', render: (row) => row.frequency },
  { key: 'reminders', label: 'Rappels à', render: (row) => row.reminders },
  {
    key: 'next',
    label: 'Prochaine échéance',
    render: (row) =>
      row.next ? (
        <>
          <Link href={row.next.url}>{row.next.label}</Link>
          {row.next.late && (
            <div>
              <Status kind="todo" label="En retard" />
            </div>
          )}
        </>
      ) : (
        <span className="ui-muted">Aucune échéance ouverte</span>
      ),
  },
]
