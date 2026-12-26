// RELEVÉS BANCAIRES : déposer un fichier CODA ou l'export Excel de Beobank, et
// la liste des fichiers déjà importés. Rendu par `Finance::CodaImportsController#index`.
import { Head, Link, useForm } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Card, Empty, FileField, Notice, PageHeader, Status, Table, type Column, type StatusKind } from '../../../components/ui'

export type CodaFile = {
  id: number
  filename: string
  createdOn: string | null
  statementsCount: number
  entriesCount: number
  status: { kind: StatusKind; label: string }
  url: string
}

export type Props = {
  guide: GuideProps
  imports: CodaFile[]
  accountsWithoutIban: { id: number; name: string; url: string }[]
  urls: { create: string }
}

export default function Index({ guide, imports, accountsWithoutIban, urls }: Props) {
  const form = useForm<{ file: File | null }>({ file: null })

  return (
    <>
      <Head title="Import CODA" />
      <PageHeader dense title="Import CODA" phrase="Le relevé de la banque devient des lignes à affecter." />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Card
          title="Déposer un relevé"
          sub="Un fichier CODA, même s’il réunit plusieurs comptes, ou l’export Excel de Beobank (.xlsx). Un fichier qui ne se referme pas sur lui-même est refusé en entier, avec l’écart chiffré. Redéposer un fichier déjà importé ne crée rien."
        >
          <form
            className="ui-bk-inline"
            onSubmit={(event) => {
              event.preventDefault()
              form.post(urls.create)
            }}
          >
            <FileField label="Fichier" hideLabel accept=".cod,.coda,.txt,text/plain,.xlsx" onFiles={([file]) => form.setData('file', file ?? null)} />
            <Button type="submit" variant="primary" loading={form.processing}>
              Importer
            </Button>
          </form>
        </Card>
        {accountsWithoutIban.length > 0 && (
          <Notice tone="todo" title="Ces comptes en banque n’ont pas d’IBAN">
            L’import ne pourra pas reconnaître leurs relevés :{' '}
            {accountsWithoutIban.map((account, index) => (
              <span key={account.id}>
                {index > 0 && ', '}
                {account.name} (<a href={account.url}>ajouter l’IBAN</a>)
              </span>
            ))}
            .
          </Notice>
        )}
        <Card title="Fichiers importés" badge={imports.length}>
          <Table caption="Fichiers importés" rows={imports} rowKey={(row) => row.id} columns={COLUMNS} empty={<Empty>Aucun fichier importé pour l’instant.</Empty>} />
        </Card>
      </div>
    </>
  )
}

const COLUMNS: Column<CodaFile>[] = [
  {
    key: 'filename',
    label: 'Fichier',
    render: (row) => (
      <Link className="ui-row-t" href={row.url}>
        {row.filename}
      </Link>
    ),
  },
  { key: 'created', label: 'Créé le', render: (row) => row.createdOn ?? '—' },
  { key: 'statements', label: 'Relevés', align: 'right', render: (row) => row.statementsCount },
  { key: 'entries', label: 'Lignes', align: 'right', mobile: 'aside', render: (row) => row.entriesCount },
  { key: 'status', label: 'Statut', mobile: 'bare', render: (row) => <Status {...row.status} /> },
]
