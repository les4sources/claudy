// PAIEMENTS : le journal de l'argent reçu ou attendu, une année à la fois. Un
// paiement se corrige depuis la fiche de son séjour, qui s'ouvre d'ici.
// Rendu par `PaymentsController#index` (`Payments::PageProps`).
import { Head, Link } from '@inertiajs/react'

import { PaymentSource } from '../../components/payments/PaymentSource'
import type { Payment } from '../../components/payments/types'
import { Empty, Money, PageHeader, Segmented, Status, StayModal, Table, type Segment } from '../../components/ui'

export type Props = { payments: Payment[]; year: number | null; years: Segment[] }

export default function Index({ payments, year, years }: Props) {
  return (
    <StayModal>
      <Head title="Paiements" />
      <PageHeader title="Paiements" phrase={year ? `${payments.length} paiement${payments.length > 1 ? 's' : ''} en ${year}.` : undefined} />
      <div className="ui-stack">
        {years.length > 1 && <Segmented label="Année" items={years} />}
        <section className="ui-card ui-list-card" aria-label="Les paiements">
          <Table
            caption={`Paiements ${year ?? ''}`}
            rows={payments}
            rowKey={(payment) => payment.id}
            empty={<Empty title="Aucun paiement">Les paiements des séjours et du coworking arrivent ici.</Empty>}
            columns={[
              {
                key: 'source',
                label: 'Séjour',
                render: (payment) => (
                  <>
                    <PaymentSource source={payment.source} />
                    <small className="ui-xp-sub">{payment.source.dates ?? payment.source.type}</small>
                  </>
                ),
              },
              {
                key: 'date',
                label: 'Date',
                mobile: 'bare',
                render: (payment) => <span title={payment.dateNote ?? undefined}>{payment.date ?? 'Date non disponible'}</span>,
              },
              { key: 'method', label: 'Moyen', mobile: 'bare', render: (payment) => payment.method ?? '—' },
              { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (payment) => <Money cents={payment.amountCents} /> },
              { key: 'status', label: 'Statut', mobile: 'bare', render: (payment) => payment.status && <Status {...payment.status} /> },
              {
                key: 'total',
                label: 'État du séjour',
                mobile: 'hide',
                render: (payment) => (payment.source.status ? <Status {...payment.source.status} /> : '—'),
              },
              {
                key: 'more',
                label: 'Détails',
                align: 'right',
                actions: true,
                render: (payment) => (
                  <Link className="ui-btn ui-btn-g ui-btn-s" href={payment.url} aria-label={`Détails du paiement de ${payment.source.name}`}>
                    Détails
                  </Link>
                ),
              },
            ]}
          />
        </section>
      </div>
    </StayModal>
  )
}
