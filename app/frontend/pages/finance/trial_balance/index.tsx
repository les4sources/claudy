// LA BALANCE : report, débit, crédit et solde de chaque compte. L'égalité
// débit = crédit se lit d'abord : c'est le contrôle qui se fait tout seul, et le
// seul chiffre qu'on regarde avant de croire le reste. Rendu par
// `Finance::TrialBalanceController#index`.
import { Head } from '@inertiajs/react'

import { EntityFilter, ExportButtons, ExportNote, PeriodForm, type BooksScope } from '../../../components/finance/Books'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Empty, Money, Notice, PageHeader, Table, type Column } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Amounts = { openingCents: number; debitCents: number; creditCents: number; closingCents: number }
type AccountRow = Amounts & { id: number; code: string; name: string; url: string }

export type Props = BooksScope & { guide: GuideProps; balanced: boolean; rows: AccountRow[]; totals: Amounts }

export default function Index({ guide, balanced, rows, totals, ...scope }: Props) {
  return (
    <>
      <Head title="Balance" />
      <PageHeader dense title="Balance" phrase="Le solde de chaque compte sur la période." actions={<ExportButtons scope={scope} />} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <EntityFilter entities={scope.entities} />
        <PeriodForm period={scope.period} />
        <ExportNote scope={scope} />
        {rows.length === 0 ? (
          <Empty title="Aucune écriture sur cette période">Élargis les dates, ou choisis une autre structure.</Empty>
        ) : (
          <>
            <Notice tone={balanced ? 'ok' : 'no'} title={balanced ? 'Équilibrée' : `${formatCents(totals.debitCents - totals.creditCents)} d’écart`}>
              Total débit {formatCents(totals.debitCents)}, total crédit {formatCents(totals.creditCents)}.
            </Notice>
            <section className="ui-card ui-list-card" aria-label="Les comptes">
              <Table caption="La balance, compte par compte" columns={COLUMNS} rows={rows} rowKey={(row) => row.id} totals={{ label: 'Total', values: amounts(totals) }} />
            </section>
            <p className="ui-hint">
              Report : le solde du compte avant le {scope.period.fromLabel}. L’à-nouveau est une écriture du premier jour de l’exercice, il se lit dans les mouvements.
              {totals.openingCents !== 0 && ' Le total des reports n’est pas à zéro : le résultat des exercices précédents n’a pas encore été affecté.'}
            </p>
          </>
        )}
      </div>
    </>
  )
}

const amounts = (row: Amounts) => ({
  opening: <Money cents={row.openingCents} />,
  debit: <Money cents={row.debitCents} />,
  credit: <Money cents={row.creditCents} />,
  closing: <Money cents={row.closingCents} strong />,
})

const COLUMNS: Column<AccountRow>[] = [
  {
    key: 'account',
    label: 'Compte',
    render: (row) => (
      <a href={row.url} title={`Grand livre de ${row.code} ${row.name}`}>
        <span className="ui-bk-code">{row.code}</span> {row.name}
      </a>
    ),
  },
  { key: 'opening', label: 'Report', align: 'right', render: (row) => amounts(row).opening },
  { key: 'debit', label: 'Débit', align: 'right', render: (row) => amounts(row).debit },
  { key: 'credit', label: 'Crédit', align: 'right', render: (row) => amounts(row).credit },
  { key: 'closing', label: 'Solde', align: 'right', mobile: 'aside', render: (row) => amounts(row).closing },
]
