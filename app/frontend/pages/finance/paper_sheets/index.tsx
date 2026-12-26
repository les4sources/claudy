// FICHES PAPIER du bar et du cellier : une par mois et par canal. Rendu par
// `Finance::PaperSheetsController#index` (`PaperSheets::PageProps`).
import { Head, Link } from '@inertiajs/react'

import { Button, Empty, Money, PageHeader, Status, Table, type StatusKind } from '../../../components/ui'

type Sheet = {
  id: number
  month: string
  channel: string
  status: { kind: StatusKind; label: string }
  entriesCount: number
  totalCents: number
  url: string
}

export type Props = { sheets: Sheet[]; urls: { new: string } }

export default function Index({ sheets, urls }: Props) {
  return (
    <>
      <Head title="Fiches papier" />
      <PageHeader
        title="Fiches papier"
        phrase="Ce qui se note au bar et au cellier, recopié ici."
        actions={
          <Button variant="primary" icon="plus" href={urls.new}>
            Nouvelle fiche
          </Button>
        }
      />
      <section className="ui-card ui-list-card" aria-label="Les fiches">
        <Table
          caption="Les fiches papier"
          rows={sheets}
          rowKey={(sheet) => sheet.id}
          empty={<Empty title="Aucune fiche">Crée une fiche par mois et par canal, puis encode-la : une ligne par produit, une colonne par compte.</Empty>}
          columns={[
            {
              key: 'month',
              label: 'Mois',
              render: (sheet) => (
                <>
                  <Link className="ui-row-t" href={sheet.url}>
                    {sheet.month}
                  </Link>
                  <div>
                    <Status kind={sheet.status.kind} label={sheet.status.label} />
                  </div>
                </>
              ),
            },
            { key: 'channel', label: 'Canal', render: (sheet) => sheet.channel },
            { key: 'entries', label: 'Écritures', align: 'right', render: (sheet) => sheet.entriesCount },
            { key: 'total', label: 'Total', align: 'right', mobile: 'aside', render: (sheet) => <Money cents={sheet.totalCents} strong /> },
          ]}
        />
      </section>
    </>
  )
}
