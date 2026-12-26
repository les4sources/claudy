// Les packs de coworking. Rendu par `CoworkingPacksController#index`
// (`Coworking::PackProps`).
import { Head, Link } from '@inertiajs/react'

import { Badge, Button, Empty, Money, PageHeader, Status, Table, type StatusKind } from '../../components/ui'

export type Pack = {
  id: number
  client: string
  name: string
  priceCents: number
  daysTotal: number
  daysRemaining: number
  expiresOn: string
  expired: boolean
  payment: { kind: StatusKind; label: string }
}

export type Props = { packs: (Pack & { url: string })[]; newUrl: string }

export default function Index({ packs, newUrl }: Props) {
  return (
    <>
      <Head title="Coworking" />
      <PageHeader
        title="Coworking"
        phrase="Les packs de journées vendus et ce qu’il en reste."
        actions={
          <Button variant="primary" icon="plus" href={newUrl}>
            Nouveau pack
          </Button>
        }
      />
      <section className="ui-card ui-list-card" aria-label="Les packs">
        <Table
          caption="Les packs de coworking"
          rows={packs}
          rowKey={(pack) => pack.id}
          empty={<Empty title="Aucun pack">Vends le premier avec « Nouveau pack ».</Empty>}
          columns={[
            { key: 'client', label: 'Client', render: (pack) => <Link href={pack.url}>{pack.client}</Link> },
            { key: 'name', label: 'Pack', render: (pack) => pack.name },
            { key: 'price', label: 'Prix', align: 'right', render: (pack) => <Money cents={pack.priceCents} /> },
            { key: 'left', label: 'Journées restantes', align: 'right', render: (pack) => `${pack.daysRemaining} sur ${pack.daysTotal}` },
            {
              key: 'expires',
              label: 'Expire le',
              render: (pack) => (
                <>
                  {pack.expiresOn} {pack.expired && <Badge tone="red">expiré</Badge>}
                </>
              ),
            },
            { key: 'payment', label: 'Paiement', render: (pack) => <Status {...pack.payment} /> },
          ]}
        />
      </section>
    </>
  )
}
