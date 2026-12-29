// UN FICHIER IMPORTÉ : son bilan, puis ses relevés compte par compte.
// Rendu par `Finance::CodaImportsController#show`.
import { Head } from '@inertiajs/react'

import { Amount, parts } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Card, Money, PageHeader, Stat, Stats, Status, Table, type Column } from '../../../components/ui'
import type { CodaFile } from './index'

type Statement = {
  id: number
  account: string
  label: string
  date: string | null
  oldBalanceCents: number
  newBalanceCents: number
  detail: string
  entriesCount: number
}

export type Props = {
  guide: GuideProps
  file: CodaFile & { report: string | null }
  statements: Statement[]
  urls: { index: string; unallocated: string }
}

export default function Show({ guide, file, statements, urls }: Props) {
  return (
    <>
      <Head title={file.filename} />
      <PageHeader
        dense
        title={file.filename}
        crumbs={[{ label: 'Import CODA', href: urls.index }, { label: file.filename }]}
        tags={<Status {...file.status} />}
        actions={
          <Button variant="primary" href={urls.unallocated}>
            Voir les lignes à affecter
          </Button>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Stats label="Bilan de l’import">
          <Stat label="Relevés" value={file.statementsCount} />
          <Stat label="Lignes créées" value={file.entriesCount} />
          <Stat label="Créé le" value={file.createdOn ?? '—'} />
        </Stats>
        {file.report && (
          <Card title="Rapport">
            <p className="ui-body ui-bk-pre">{file.report}</p>
          </Card>
        )}
        <Card title="Relevés" badge={statements.length}>
          <Table caption="Relevés du fichier" rows={statements} rowKey={(row) => row.id} columns={COLUMNS} />
        </Card>
      </div>
    </>
  )
}

const newBalance = (row: Statement) =>
  parts('Nouveau solde', [['Ancien solde', row.oldBalanceCents], ['Les lignes du relevé', row.newBalanceCents - row.oldBalanceCents, row.detail]], `${row.account} · ${row.label}`)

const COLUMNS: Column<Statement>[] = [
  { key: 'account', label: 'Compte', render: (row) => row.account },
  {
    key: 'label',
    label: 'Relevé',
    render: (row) => (
      <>
        {row.label}
        {row.date && <small className="ui-xp-sub">{row.date}</small>}
      </>
    ),
  },
  { key: 'old', label: 'Ancien solde', align: 'right', render: (row) => <Money cents={row.oldBalanceCents} /> },
  { key: 'new', label: 'Nouveau solde', align: 'right', mobile: 'aside', render: (row) => <Amount cents={row.newBalanceCents} detail={newBalance(row)} strong /> },
  { key: 'entries', label: 'Lignes', align: 'right', render: (row) => row.entriesCount },
]
