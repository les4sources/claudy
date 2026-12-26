// LES MÉNAGES : qui vit sur le domaine, qui y participe. Rendu par
// `Finance::HouseholdsController#index` (`Households::PageProps`).
import { Head, Link } from '@inertiajs/react'

import type { Household } from '../../../components/accounts/HouseholdForm'
import { Button, Empty, PageHeader, Status, Table } from '../../../components/ui'

export type Props = { households: Household[]; urls: { new: string; accounts: string } }

export default function Index({ households, urls }: Props) {
  return (
    <>
      <Head title="Ménages" />
      <PageHeader
        crumbs={[{ label: 'Comptes courants', href: urls.accounts }, { label: 'Ménages' }]}
        title="Ménages"
        actions={
          <Button variant="primary" icon="plus" href={urls.new}>
            Nouveau ménage
          </Button>
        }
      />
      <section className="ui-card ui-list-card" aria-label="Les ménages">
        <Table
          caption="Les ménages"
          rows={households}
          rowKey={(household) => household.id}
          empty={<Empty title="Aucun ménage">Crée le premier, puis ouvre son compte.</Empty>}
          columns={[
            {
              key: 'name',
              label: 'Ménage',
              render: (household) => (
                <>
                  <Link className="ui-row-t" href={household.url}>
                    {household.name}
                  </Link>
                  {household.movedOutOn && <Status kind="off" label={`Parti le ${household.movedOutOn}`} />}
                </>
              ),
            },
            { key: 'kind', label: 'Type', mobile: 'bare', render: (household) => household.kind },
            { key: 'adults', label: 'Adultes', align: 'right', render: (household) => household.adults },
            { key: 'children', label: 'Enfants', align: 'right', render: (household) => household.children },
            { key: 'in', label: 'Arrivée', render: (household) => household.movedInOn ?? 'Non renseignée' },
          ]}
        />
      </section>
    </>
  )
}
