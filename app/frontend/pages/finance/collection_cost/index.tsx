// LE COÛT D'ENCAISSEMENT : ce que coûte le fait d'être payé par carte, puis les
// justificatifs mensuels de Stripe. Rendu par
// `Finance::CollectionCostController#index`.
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { PeriodForm, type Period } from '../../../components/finance/Books'
import { FeeInvoiceDialog, type FeeMonth } from '../../../components/finance/FeeInvoiceDialog'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Button, Card, Code, Empty, Money, Notice, PageHeader, Stat, Stats, Status, Table, type Column } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type CostRow = { label: string; basisLabel: string; payouts: number; grossCents: number; feesCents: number; netCents: number; rateLabel: string | null }

export type Props = {
  guide: GuideProps
  period: Period
  total: { grossCents: number; feesCents: number; rateLabel: string | null }
  transferCents: number
  rows: CostRow[]
  feeMonths: FeeMonth[]
  depositUrl: string
}

export default function Index({ guide, period, total, transferCents, rows, feeMonths, depositUrl }: Props) {
  const [deposit, setDeposit] = useState<FeeMonth | null>(null)
  return (
    <>
      <Head title="Coût d’encaissement" />
      <PageHeader dense title="Coût d’encaissement" phrase="Ce que coûte le fait d’être payé par carte." />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <PeriodForm period={period} />
        <Stats label="En résumé">
          <Stat label="Encaissé par carte" value={formatCents(total.grossCents)} />
          <Stat label="Commissions" value={formatCents(total.feesCents)} />
          <Stat label="Taux effectif" value={total.rateLabel ?? '—'} />
        </Stats>
        <Notice title="Un virement ne coûte aucune commission">
          Sur la même période, {formatCents(transferCents)} sont entrés par virement bancaire, sans frais. Sur des séjours à quatre chiffres, l’écart avec la carte se compte en dizaines
          d’euros par séjour.
        </Notice>
        {rows.length === 0 ? (
          <Empty title="Aucun versement Stripe synchronisé sur cette période">
            Lance <Code>rake stripe:sync_payouts SINCE=2026-01-01</Code> pour voir ce qu’il y aurait à importer : la tâche ne fait qu’un essai par défaut.
          </Empty>
        ) : (
          <section className="ui-card ui-list-card" aria-label="Les comptes Stripe">
            <Table caption="Commissions par compte Stripe" columns={COSTS} rows={rows} rowKey={(row) => row.label} />
          </section>
        )}
        <div id="justificatifs">
          <Card
            title="Justificatifs Stripe"
            sub="Les frais sont déjà comptabilisés par la ventilation des versements : ce document ne crée aucune écriture, il archive la facture mensuelle pour qu’un contrôle la trouve."
          >
            <Table
              caption="Justificatifs mensuels des frais Stripe"
              columns={feeColumns(setDeposit)}
              rows={feeMonths}
              rowKey={(row) => row.key}
              empty={<Empty title="Aucun frais compté sur cette période">Et aucun justificatif déposé.</Empty>}
            />
            <p className="ui-hint">
              Le montant se relève seul chez Stripe chaque matin pour les mois terminés. Le PDF, lui, ne s’obtient que dans le Dashboard Stripe (Paramètres › Plans et tarifs › Historique des
              factures), à partir du 10 du mois suivant.
            </p>
          </Card>
        </div>
      </div>
      {deposit && <FeeInvoiceDialog key={deposit.key} row={deposit} url={depositUrl} onClose={() => setDeposit(null)} />}
    </>
  )
}

const COSTS: Column<CostRow>[] = [
  { key: 'label', label: 'Compte', render: (row) => <Named label={row.label} under={row.basisLabel} /> },
  { key: 'payouts', label: 'Versements', align: 'right', render: (row) => row.payouts },
  { key: 'gross', label: 'Brut', align: 'right', render: (row) => <Money cents={row.grossCents} /> },
  { key: 'fees', label: 'Commissions', align: 'right', mobile: 'aside', render: (row) => <Money cents={row.feesCents} strong /> },
  { key: 'net', label: 'Net reçu', align: 'right', render: (row) => <Money cents={row.netCents} /> },
  { key: 'rate', label: 'Taux', align: 'right', render: (row) => row.rateLabel ?? '—' },
]

function Named({ label, under }: { label: string; under: string }) {
  return (
    <>
      <b>{label}</b>
      <span className="ui-bk-under">{under}</span>
    </>
  )
}

const feeColumns = (open: (row: FeeMonth) => void): Column<FeeMonth>[] => [
  { key: 'month', label: 'Mois', render: (row) => <b className="ui-nowrap">{row.monthLabel}</b> },
  { key: 'account', label: 'Compte', render: (row) => <Named label={row.label} under={row.basisLabel} /> },
  { key: 'counted', label: 'Compté par Claudy', align: 'right', render: (row) => <Money cents={row.countedCents} /> },
  {
    key: 'declared',
    label: 'Déclaré par Stripe',
    align: 'right',
    render: (row) =>
      row.declaredCents === null ? (
        '—'
      ) : (
        <>
          <Money cents={row.declaredCents} />
          {row.fetched && <span className="ui-bk-under">relevé chez Stripe</span>}
        </>
      ),
  },
  { key: 'gap', label: 'Écart', align: 'right', render: (row) => <Gap row={row} /> },
  {
    key: 'document',
    label: 'Justificatif',
    mobile: 'bare',
    render: (row) =>
      row.documentUrl && row.removeUrl ? (
        <div className="ui-bk-gestures is-line">
          <Button small variant="ghost" href={row.documentUrl} external>
            Voir le PDF
          </Button>
          <ActionButton href={row.removeUrl} method="delete" small variant="ghost" confirm={{ title: 'Retirer ce justificatif ?', text: 'Le PDF sera détaché du mois.', confirmLabel: 'Retirer', danger: true }}>
            Retirer
          </ActionButton>
        </div>
      ) : (
        <Button small onClick={() => open(row)}>
          Déposer
        </Button>
      ),
  },
]

function Gap({ row }: { row: FeeMonth }) {
  if (row.gapCents === null) return '—'
  return row.hasGap ? <Money cents={row.gapCents} signed strong /> : <Status kind="ok" label="Identique" />
}
