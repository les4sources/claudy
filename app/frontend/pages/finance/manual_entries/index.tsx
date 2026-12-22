// Comptabilité › Livres › Opérations diverses (Michael, 2026-12-22) : les
// écritures tapées à la main (régularisations, extournes, reclassements).
// Rendu par `Finance::ManualEntriesController#index`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Empty, Money, PageHeader, Segmented, Status, Table, type Column, type Segment, type StatusKind } from '../../../components/ui'

export type EntryRow = {
  id: number
  dateLabel: string
  reference: string | null
  label: string
  entity: string
  author: string | null
  totalCents: number
  state: { kind: StatusKind; label: string } | null
  url: string
}

export type Props = {
  guide: GuideProps
  entities: Segment[]
  entries: EntryRow[]
  newUrl: string
}

export default function Index({ guide, entities, entries, newUrl }: Props) {
  const columns: Column<EntryRow>[] = [
    { key: 'date', label: 'Date', render: (row) => row.dateLabel, mobile: 'line' },
    {
      key: 'label',
      label: 'Opération',
      mobile: 'title',
      render: (row) => (
        <>
          <Link href={row.url}>{row.label}</Link>
          <div className="ui-small ui-muted">
            {row.reference} · {row.entity}
          </div>
        </>
      ),
    },
    { key: 'author', label: 'Passée par', render: (row) => row.author ?? '—' },
    { key: 'state', label: 'État', mobile: 'bare', render: (row) => (row.state ? <Status kind={row.state.kind} label={row.state.label} /> : null) },
    { key: 'total', label: 'Montant', align: 'right', mobile: 'aside', render: (row) => <Money cents={row.totalCents} /> },
  ]

  return (
    <>
      <Head title="Opérations diverses" />
      <PageHeader
        over="Comptabilité · Livres"
        title="Opérations diverses"
        phrase="Ce qu’aucune pièce ne produit : régularisations, extournes, reclassements."
        actions={
          <Button variant="primary" icon="plus" href={newUrl}>
            Nouvelle opération diverse
          </Button>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Segmented label="Structure" items={entities} />
        <Table
          columns={columns}
          rows={entries}
          rowKey={(row) => row.id}
          caption="Opérations diverses"
          empty={<Empty title="Aucune opération diverse">Les régularisations et les reclassements passés à la main apparaîtront ici.</Empty>}
        />
      </div>
    </>
  )
}
