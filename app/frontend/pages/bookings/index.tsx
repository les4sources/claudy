// Les réservations d'avant les séjours, hébergements ou espaces : on les
// consulte. Une ligne ouvre son séjour en panneau ; sans séjour, sa vieille fiche.
// Rendu par `BookingsController` et `SpaceBookingsController` (`Bookings::ListProps`).
import { Head } from '@inertiajs/react'

import type { StatusOf } from '../../components/stays/types'
import { Button, Empty, OPEN_STAY, PageHeader, PLATFORMS, PlatformIcon, Pagination, Segmented, Status, StayModal, Table, type Platform, type Segment } from '../../components/ui'

export type BookingRow = {
  id: number
  name: string
  url: string
  stay: boolean
  platform: Platform | null
  dates: string
  length: string
  place: string
  status: StatusOf
  muted: boolean
  payment: StatusOf | null
  invoice: StatusOf | null
  publicUrl: string
}

export type Props = {
  kind: 'lodging' | 'space'
  past: boolean
  bookings: BookingRow[]
  total: number
  page: number
  pages: number
  perPage: number | null
  kinds: Segment[]
  periods: Segment[]
  urls: { stays: string; list: string }
}

export default function Index({ kind, past, bookings, total, page, pages, perPage, kinds, periods, urls }: Props) {
  const title = kind === 'space' ? 'Anciennes réservations d’espaces' : 'Anciennes réservations d’hébergement'
  const plural = total > 1 ? 's' : ''
  return (
    <StayModal>
      <Head title={title} />
      <PageHeader
        title={title}
        crumbs={[{ label: 'Séjours', href: urls.stays }, { label: title }]}
        phrase={`${total} réservation${plural} ${past ? `passée${plural}` : 'à venir ou en cours'}.`}
        intro="Pour créer ou modifier, passe par le séjour."
      />
      <div className="ui-stack">
        <div className="ui-sy-bar">
          <Segmented label="Type de réservation" items={kinds} />
          <Segmented label="Période" items={periods} />
        </div>
        <section className="ui-card ui-list-card" aria-label={title}>
        <Table
          rows={bookings}
          rowKey={(row) => row.id}
          rowClass={(row) => (row.muted ? 'is-muted' : undefined)}
          caption={title}
          empty={<Empty title="Aucune réservation ici">{past ? 'Rien de passé dans cette liste.' : 'Rien à venir dans cette liste.'}</Empty>}
          columns={[
            {
              key: 'name',
              label: 'Nom',
              render: (row) => (
                <span className="ui-sy-who">
                  <a href={row.url} {...(row.stay ? OPEN_STAY : {})}>
                    {row.name}
                  </a>
                  {row.platform && (
                    <span title={PLATFORMS[row.platform]}>
                      <PlatformIcon platform={row.platform} />
                      <span className="ui-sr">{PLATFORMS[row.platform]}</span>
                    </span>
                  )}
                </span>
              ),
            },
            {
              key: 'dates',
              label: 'Dates',
              render: (row) => (
                <>
                  {row.dates}
                  <small className="ui-xp-sub">{row.length}</small>
                </>
              ),
            },
            { key: 'place', label: kind === 'space' ? 'Espaces' : 'Hébergement', render: (row) => row.place || 'Pas renseigné' },
            { key: 'status', label: 'Statut', mobile: 'bare', render: (row) => <Status {...row.status} /> },
            {
              key: 'money',
              label: 'Paiement et facture',
              mobile: 'bare',
              render: (row) => (
                <span className="ui-sy-states">
                  {row.payment && <Status {...row.payment} />}
                  {row.invoice && <Status {...row.invoice} />}
                </span>
              ),
            },
            {
              key: 'actions',
              label: 'Page client',
              actions: true,
              align: 'right',
              render: (row) => (
                <Button small variant="ghost" icon="external" external href={row.publicUrl} aria-label={`Page client de ${row.name}`}>
                  Page client
                </Button>
              ),
            },
          ]}
        />
        </section>
        <Pagination page={page} pages={pages} total={total} perPage={perPage ?? undefined} hrefFor={(n) => `${urls.list}?page=${n}`} />
      </div>
    </StayModal>
  )
}
