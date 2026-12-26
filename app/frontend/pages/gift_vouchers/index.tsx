// Les bons cadeaux vendus, en ligne et à l'accueil.
// Rendu par `GiftVouchersController#index` (`GiftVouchers::PageProps`).
import { Head, Link } from '@inertiajs/react'

import { Button, Code, Empty, Money, PageHeader, Stat, Stats, Status, Table, type StatusKind } from '../../components/ui'

export type Voucher = {
  id: number
  code: string
  url: string
  amountCents: number
  // Ce qu'il en reste, quand il a déjà servi.
  balanceCents: number | null
  buyer: { name: string; email: string }
  recipient: string | null
  scheduledOn: string | null
  soldOn: string
  online: boolean
  expiresOn: string | null
  status: { kind: StatusKind; label: string }
}

export type Props = {
  outstandingCents: number
  activeCount: number
  pendingCount: number
  vouchers: Voucher[]
  urls: { new: string; public: string }
}

export default function Index({ outstandingCents, activeCount, pendingCount, vouchers, urls }: Props) {
  return (
    <>
      <Head title="Bons cadeaux" />
      <PageHeader
        title="Bons cadeaux"
        actions={
          <>
            <Button icon="external" href={urls.public} external>
              Page d’achat
            </Button>
            <Button variant="primary" icon="plus" href={urls.new}>
              Vendu à l’accueil
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <Stats label="Les bons en chiffres">
          <Stat label="À honorer" value={<Money cents={outstandingCents} />} sub="Solde des bons valables : c’est le compte 489100." />
          <Stat label="Bons valables" value={activeCount} />
          <Stat label="Paiement en attente" value={pendingCount} sub="Achats en ligne abandonnés ou virements pas encore reçus." />
        </Stats>
        <section className="ui-card ui-list-card" aria-label="Les bons">
          <Table
            caption="Les bons cadeaux"
            rows={vouchers}
            rowKey={(voucher) => voucher.id}
            empty={<Empty title="Aucun bon cadeau">Les ventes en ligne et à l’accueil arrivent ici.</Empty>}
            columns={[
              {
                key: 'code',
                label: 'Code',
                render: (voucher) => (
                  <Link href={voucher.url}>
                    <Code>{voucher.code}</Code>
                  </Link>
                ),
              },
              {
                key: 'amount',
                label: 'Montant',
                align: 'right',
                render: (voucher) => (
                  <>
                    <Money cents={voucher.amountCents} />
                    {voucher.balanceCents !== null && (
                      <small className="ui-xp-sub">
                        reste <Money cents={voucher.balanceCents} />
                      </small>
                    )}
                  </>
                ),
              },
              {
                key: 'buyer',
                label: 'Acheté par',
                render: (voucher) => (
                  <>
                    {voucher.buyer.name}
                    <small className="ui-xp-sub">{voucher.buyer.email}</small>
                  </>
                ),
              },
              {
                key: 'recipient',
                label: 'Pour',
                render: (voucher) => (
                  <>
                    {voucher.recipient ?? '—'}
                    {voucher.scheduledOn && <small className="ui-xp-sub">envoi le {voucher.scheduledOn}</small>}
                  </>
                ),
              },
              {
                key: 'sold',
                label: 'Vendu',
                render: (voucher) => (
                  <>
                    {voucher.soldOn}
                    <small className="ui-xp-sub">{voucher.online ? 'en ligne' : 'à l’accueil'}</small>
                  </>
                ),
              },
              { key: 'expires', label: 'Valable jusqu’au', render: (voucher) => voucher.expiresOn ?? '—' },
              { key: 'status', label: 'Statut', render: (voucher) => <Status {...voucher.status} /> },
            ]}
          />
        </section>
      </div>
    </>
  )
}
