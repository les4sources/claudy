// CHARGES FIXES : ce que la maison paie à date fixe, écrit une fois pour que la
// trésorerie le projette. Rendu par `Finance::RecurringExpensesController#index`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Empty, Money, PageHeader, Segmented, Status, Table, type Column, type Segment } from '../../../components/ui'

type Expense = {
  id: number
  label: string
  active: boolean
  amountCents: number
  yearlyCents: number
  sub: string
  frequency: string
  nextDue: string | null
  url: string
}

export type Props = {
  guide: GuideProps
  entities: Segment[]
  expenses: Expense[]
  yearlyCents: number
  entityName: string | null
  urls: { new: string; treasury: string }
}

export default function Index({ guide, entities, expenses, yearlyCents, entityName, urls }: Props) {
  return (
    <>
      <Head title="Charges fixes" />
      <PageHeader
        dense
        title="Charges fixes"
        phrase="Une charge fixe s’écrit une fois, elle ne se recopie pas chaque mois."
        actions={
          <Link className="ui-btn ui-btn-p" href={urls.new}>
            Nouvelle charge
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <p className="ui-body">
          Montant, fréquence, première échéance : la <a href={urls.treasury}>trésorerie</a> en projette les occurrences sur 90 jours. Ce n’est qu’une
          prévision, rien n’est comptabilisé. Quand la vraie facture du même tiers est encodée, elle remplace l’estimation pour sa période.
        </p>
        <Segmented label="Structure" items={entities} />
        <section className="ui-card ui-list-card" aria-label="Les charges fixes">
          <Table
            caption="Les charges fixes"
            rows={expenses}
            rowKey={(expense) => expense.id}
            columns={COLUMNS}
            empty={
              <Empty title={entityName ? `Aucune charge fixe pour ${entityName}` : 'Aucune charge fixe'}>
                Un abonnement internet, une assurance, un remboursement d’emprunt : tout ce qui revient à date fixe.
              </Empty>
            }
            totals={{
              label: entityName ? `Charges actives de ${entityName}, sur un an` : 'Charges actives, toutes structures, sur un an',
              values: { yearly: <Money cents={yearlyCents} strong /> },
            }}
          />
        </section>
      </div>
    </>
  )
}

const COLUMNS: Column<Expense>[] = [
  {
    key: 'label',
    label: 'Charge',
    render: (expense) => (
      <>
        <Link className="ui-row-t" href={expense.url}>
          {expense.label}
        </Link>
        <small className="ui-xp-sub">{expense.sub}</small>
        {!expense.active && (
          <div>
            <Status kind="off" label="Inactive" />
          </div>
        )}
      </>
    ),
  },
  { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (expense) => <Money cents={expense.amountCents} /> },
  { key: 'frequency', label: 'Fréquence', render: (expense) => expense.frequency },
  { key: 'next', label: 'Prochaine échéance', render: (expense) => expense.nextDue ?? <span className="ui-muted">Terminée</span> },
  { key: 'yearly', label: 'Sur un an', align: 'right', render: (expense) => <Money cents={expense.yearlyCents} /> },
]
