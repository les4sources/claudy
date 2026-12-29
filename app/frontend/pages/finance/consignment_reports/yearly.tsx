// L'ANNÉE DU DÉPÔT-VENTE, par artisan : ce qu'on envoie au comptable, et ce que
// l'artisan demande pour sa déclaration. Rendu par
// `Finance::ConsignmentReportsController#yearly`.
import { Head, Link } from '@inertiajs/react'

import { Amount, parts, type Detail } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { PeriodArrows } from '../../../components/finance/PeriodArrows'
import { Button, Empty, PageHeader, Table, type Column } from '../../../components/ui'

type Totals = { reports: number; settled: number; grossCents: number; commissionCents: number; netCents: number }
type Share = { label: string; url: string; grossCents: number; commissionCents: number; netCents: number }
type YearRow = Totals & { id: number; name: string; months: Share[] }

export type Props = {
  guide: GuideProps
  year: number
  rows: YearRow[]
  totals: Totals
  urls: { previous: string; next: string; month: string; csv: string }
}

export default function Yearly({ guide, year, rows, totals, urls }: Props) {
  return (
    <>
      <Head title={`Dépôt-vente ${year}`} />
      <PageHeader
        dense
        crumbs={[{ label: 'Dépôt-vente', href: urls.month }, { label: String(year) }]}
        title={`Dépôt-vente ${year}`}
        actions={
          <>
            <PeriodArrows unit="Année" previousUrl={urls.previous} nextUrl={urls.next} />
            <Link className="ui-btn ui-btn-g" href={urls.month}>
              Mois par mois
            </Link>
            <Button href={urls.csv} icon="download">
              Exporter en CSV
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <section className="ui-card ui-list-card" aria-label="Les artisans">
          <Table
            caption={`Le dépôt-vente de ${year}, par artisan`}
            rows={rows}
            rowKey={(row) => row.id}
            columns={COLUMNS}
            totals={{ label: 'Total', values: {
                reports: totals.reports,
                settled: totals.settled,
                gross: <Amount cents={totals.grossCents} detail={byConsignor('Ventes brutes', rows, 'grossCents')} />,
                commission: <Amount cents={totals.commissionCents} detail={byConsignor('Commission', rows, 'commissionCents')} />,
                net: <Amount cents={totals.netCents} detail={byConsignor('Net artisan', rows, 'netCents')} strong />,
              } }}
            empty={<Empty title={`Aucun relevé en ${year}`}>Choisis une autre année.</Empty>}
          />
        </section>
        <p className="ui-hint">Les relevés pas encore vérifiés comptent avec leurs montants du moment.</p>
      </div>
    </>
  )
}

type Key = 'grossCents' | 'commissionCents' | 'netCents'
const byMonth = (title: string, row: YearRow, key: Key): Detail => parts(title, row.months.map((month) => [month.label, month[key], { href: month.url }]), row.name)
const byConsignor = (title: string, rows: YearRow[], key: Key) => parts(title, rows.map((row) => [row.name, row[key], byMonth(title, row, key)]), 'Artisan par artisan')

const COLUMNS: Column<YearRow>[] = [
  { key: 'name', label: 'Artisan', render: (row) => <b>{row.name}</b> },
  { key: 'reports', label: 'Relevés', align: 'right', render: (row) => row.reports },
  { key: 'settled', label: 'Réglés', align: 'right', render: (row) => row.settled },
  { key: 'gross', label: 'Ventes brutes', align: 'right', render: (row) => <Amount cents={row.grossCents} detail={byMonth('Ventes brutes', row, 'grossCents')} /> },
  { key: 'commission', label: 'Commission', align: 'right', render: (row) => <Amount cents={row.commissionCents} detail={byMonth('Commission', row, 'commissionCents')} /> },
  { key: 'net', label: 'Net artisan', align: 'right', mobile: 'aside', render: (row) => <Amount cents={row.netCents} detail={byMonth('Net artisan', row, 'netCents')} strong /> },
]
