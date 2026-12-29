// LA BALANCE ANALYTIQUE : ce que chaque pôle produit et ce qu'il coûte. La part
// non affectée est montrée comme telle, jamais répartie au prorata : un chiffre
// réparti d'office a l'air complet et ne l'est pas. Rendu par
// `Finance::AnalyticBalanceController#index`.
import { Head } from '@inertiajs/react'

import { Amount } from '../../../components/finance/Amount'
import { EntityFilter, PeriodForm, type Period } from '../../../components/finance/Books'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Empty, Notice, PageHeader, Status, Table, type Column, type Segment } from '../../../components/ui'

type Amounts = { revenueCents: number; chargesCents: number; netCents: number; details: { revenue: string; charges: string; net: string } }
type TeamRow = Amounts & { id: number | null; name: string }

export type Props = {
  guide: GuideProps
  entities: Segment[]
  period: Period
  rows: TeamRow[]
  unallocated: Amounts | null
  pending: { count: number; url: string }
}

export default function Index({ guide, entities, period, rows, unallocated, pending }: Props) {
  const all = unallocated ? [...rows, { ...unallocated, id: null, name: '' }] : rows
  return (
    <>
      <Head title="Balance analytique" />
      <PageHeader dense title="Balance analytique" phrase="Ce que chaque pôle produit et ce qu’il coûte." />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <EntityFilter entities={entities} />
        <PeriodForm period={period} />
        {pending.count > 0 && (
          <Notice tone="todo" title="Ces chiffres sont incomplets" action={<Button href={pending.url}>Affecter</Button>}>
            {pending.count > 1 ? `${pending.count} lignes de trésorerie ne sont pas encore affectées.` : 'Une ligne de trésorerie n’est pas encore affectée.'}
          </Notice>
        )}
        {all.length === 0 ? (
          <Empty title="Aucune charge ni produit comptabilisé sur cette période">Élargis les dates, ou choisis une autre structure.</Empty>
        ) : (
          <section className="ui-card ui-list-card" aria-label="Les pôles">
            <Table caption="Balance analytique, pôle par pôle" columns={COLUMNS} rows={all} rowKey={(row) => row.id ?? 'aucun'} />
          </section>
        )}
      </div>
    </>
  )
}

const COLUMNS: Column<TeamRow>[] = [
  { key: 'team', label: 'Pôle', render: (row) => (row.id ? <b>{row.name}</b> : <Status kind="todo" label="Non affecté à un pôle" />) },
  { key: 'revenue', label: 'Produits', align: 'right', render: (row) => <Amount cents={row.revenueCents} detail={row.details.revenue} /> },
  { key: 'charges', label: 'Charges', align: 'right', render: (row) => <Amount cents={row.chargesCents} detail={row.details.charges} /> },
  { key: 'net', label: 'Net', align: 'right', mobile: 'aside', render: (row) => <Amount cents={row.netCents} detail={row.details.net} signed strong /> },
]
