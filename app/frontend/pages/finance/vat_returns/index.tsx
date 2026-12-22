// Comptabilité › Clôture › TVA (Michael, 2026-12-22) : les quatre
// déclarations d'une année. Rendu par `Finance::VatReturnsController#index`.
import { Head } from '@inertiajs/react'

import { NoVatEntity, VatFilters, VatHeader, type VatScope } from '../../../components/finance/VatHeader'
import { Card, Money, Stat, Stats, Status, Table, type Column } from '../../../components/ui'

export type Quarter = {
  key: string
  label: string
  url: string
  dueLabel: string
  over: boolean
  started: boolean
  overdue: boolean
  dueCents: number
  deductibleCents: number
  balanceCents: number
  pendingCount: number
  filedLabel: string | null
  declaredCents: number | null
}

export type Props = VatScope & {
  quarters: Quarter[]
  accounts: { asOfLabel: string; owedCents: number; paidCents: number; yearCents: number } | null
}

function QuarterStatus({ quarter }: { quarter: Quarter }) {
  if (quarter.filedLabel) return <Status kind="ok" label={`Déposée le ${quarter.filedLabel}`} />
  if (!quarter.started) return <Status kind="off" label="Pas commencé" />
  if (!quarter.over) return <Status kind="pre" label="En cours" />
  if (quarter.pendingCount > 0) return <Status kind="todo" label={`${quarter.pendingCount} pièce${quarter.pendingCount > 1 ? 's' : ''} à préciser`} />
  return <Status kind="todo" label={quarter.overdue ? 'Dépôt à noter' : 'À déposer'} />
}

const columns: Column<Quarter>[] = [
  {
    key: 'label',
    label: 'Trimestre',
    render: (q) => (
      <>
        <a href={q.url}>{q.label}</a>
        <div className="ui-small ui-muted">{`À déposer et payer pour le ${q.dueLabel}`}</div>
      </>
    ),
  },
  { key: 'due', label: 'TVA due', align: 'right', render: (q) => <Money cents={q.dueCents} /> },
  { key: 'deductible', label: 'TVA déductible', align: 'right', render: (q) => <Money cents={q.deductibleCents} /> },
  { key: 'balance', label: 'À payer', align: 'right', mobile: 'aside', render: (q) => <Money cents={q.balanceCents} strong /> },
  { key: 'status', label: 'État', mobile: 'bare', render: (q) => <QuarterStatus quarter={q} /> },
]

export default function Index({ quarters, accounts, ...scope }: Props) {
  const sum = (key: 'dueCents' | 'deductibleCents' | 'balanceCents') => quarters.reduce((total, q) => total + q[key], 0)
  return (
    <>
      <Head title="TVA" />
      <div className="ui-stack">
        <VatHeader scope={scope} title="TVA" phrase={scope.entityName ? `Les déclarations de ${scope.entityName}, calculées depuis le grand livre.` : 'Les déclarations, calculées depuis le grand livre.'} />
        {accounts === null ? (
          <NoVatEntity settingsUrl={scope.settingsUrl} />
        ) : (
          <>
            <VatFilters scope={scope} />
            <Card title="Déclarations de l’année" sub="Un montant négatif est à récupérer">
              <Table
                columns={columns}
                rows={quarters}
                rowKey={(q) => q.key}
                totals={{
                  label: 'Total de l’année',
                  values: { due: <Money cents={sum('dueCents')} />, deductible: <Money cents={sum('deductibleCents')} />, balance: <Money cents={sum('balanceCents')} strong /> },
                }}
              />
            </Card>
            <Stats label={`Dans le grand livre au ${accounts.asOfLabel}`}>
              <Stat label="TVA calculée sur l’année" value={<Money cents={accounts.yearCents} />} />
              <Stat label="Déjà payée" value={<Money cents={accounts.paidCents} />} sub="Depuis la banque ou la caisse" />
              <Stat label="Reste au grand livre" value={<Money cents={accounts.owedCents} />} sub={`Comptes 411 et 451, au ${accounts.asOfLabel}`} />
            </Stats>
          </>
        )}
      </div>
    </>
  )
}
