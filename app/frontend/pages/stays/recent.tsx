// Les cent derniers séjours créés, le plus récent d'abord, par canal d'arrivée.
// Rendu par `StaysController#recent` (`Stays::ListProps`).
import { Head } from '@inertiajs/react'

import type { StatusOf } from '../../components/stays/types'
import { Badge, Button, Empty, Money, OPEN_STAY, PageHeader, Segmented, Status, StayModal, Table, type Segment } from '../../components/ui'

export type Props = {
  stays: { id: number; name: string; url: string; dates: string; source: string; status: StatusOf; totalCents: number; imposed: boolean; createdOn: string }[]
  sources: Segment[]
  urls: { index: string; new: string }
}

export default function Recent({ stays, sources, urls }: Props) {
  return (
    <StayModal>
      <Head title="Derniers séjours créés" />
      <PageHeader
        crumbs={[{ label: 'Séjours', href: urls.index }, { label: 'Derniers créés' }]}
        title="Derniers séjours créés"
        phrase="Du plus récent au plus ancien, cent au plus."
        actions={
          <Button variant="primary" icon="plus" href={urls.new}>
            Nouveau séjour
          </Button>
        }
      />
      <div className="ui-stack">
        <Segmented label="Canal" items={sources} />
        <section className="ui-card ui-list-card" aria-label="Derniers séjours créés">
          <Table
            caption="Derniers séjours créés"
            rows={stays}
            rowKey={(stay) => stay.id}
            empty={<Empty title="Aucun séjour">Rien n’est arrivé par ce canal.</Empty>}
            columns={[
              {
                key: 'name',
                label: 'Client',
                render: (stay) => (
                  <a href={stay.url} {...OPEN_STAY}>
                    {stay.name}
                  </a>
                ),
              },
              { key: 'dates', label: 'Dates', mobile: 'bare', render: (stay) => stay.dates },
              { key: 'source', label: 'Canal', mobile: 'bare', render: (stay) => <Badge>{stay.source}</Badge> },
              { key: 'status', label: 'Statut', mobile: 'bare', render: (stay) => <Status {...stay.status} /> },
              {
                key: 'total',
                label: 'Total',
                align: 'right',
                mobile: 'aside',
                render: (stay) => (
                  <>
                    <Money cents={stay.totalCents} />
                    {stay.imposed && <small className="ui-xp-sub">Prix imposé</small>}
                  </>
                ),
              },
              { key: 'created', label: 'Créé le', render: (stay) => stay.createdOn },
            ]}
          />
        </section>
      </div>
    </StayModal>
  )
}
