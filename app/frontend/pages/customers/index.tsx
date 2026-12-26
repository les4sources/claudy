// Les clients : chercher, filtrer par type, trier par nombre de séjours.
// Rendu par `CustomersController#index` (`Customers::PageProps`).
import { Head } from '@inertiajs/react'

import { Badge, Empty, FilterBar, PageHeader, Pagination, SearchFilter, Segmented, Table } from '../../components/ui'

export type Customer = { id: number; name: string; email: string | null; type: string; catchAll: boolean }

type Filters = { q: string; type: string | null; sort: string | null; direction: 'asc' | 'desc' }

export type Props = {
  customers: (Customer & { url: string; staysCount: number; upcomingCount: number })[]
  filters: Filters
  page: number
  pages: number
  total: number
  perPage: number
  url: string
}

const TYPES = [
  { value: null, label: 'Tous' },
  { value: 'individual', label: 'Particuliers' },
  { value: 'organization', label: 'Organisations' },
]

export default function Index({ customers, filters, page, pages, total, perPage, url }: Props) {
  // Chaque choix garde les autres : l'adresse dit toujours tout ce qu'on voit.
  const address = (change: Partial<Filters> & { page?: number }) => {
    const { q, type, sort, direction, page: wanted } = { ...filters, ...change }
    const params = new URLSearchParams()
    if (q) params.set('q', q)
    if (type) params.set('type', type)
    if (sort) {
      params.set('sort', sort)
      params.set('direction', direction)
    }
    if (wanted && wanted > 1) params.set('page', String(wanted))
    const query = params.toString()
    return query ? `${url}?${query}` : url
  }

  return (
    <>
      <Head title="Clients" />
      <PageHeader title="Clients" phrase={total === 0 ? undefined : `${total} client${total > 1 ? 's' : ''}${filters.q || filters.type ? ' pour cette recherche' : ''}.`} />
      <div className="ui-stack">
        <FilterBar>
          <SearchFilter value={filters.q} label="Chercher un client" placeholder="Nom, organisation, email, téléphone…" />
          <Segmented label="Type de client" items={TYPES.map(({ value, label }) => ({ label, href: address({ type: value }), current: filters.type === value }))} />
        </FilterBar>
        <section className="ui-card ui-list-card" aria-label="Les clients">
          <Table
            caption="Les clients"
            rows={customers}
            rowKey={(customer) => customer.id}
            empty={<Empty title="Personne à ce nom">Essaie avec une partie du nom, l’email ou le téléphone.</Empty>}
            sort={{
              key: filters.sort ?? '',
              direction: filters.direction,
              // Le premier clic montre qui vient le plus souvent.
              hrefFor: (sort, direction) => address({ sort, direction: filters.sort === sort ? direction : 'desc' }),
            }}
            columns={[
              {
                key: 'name',
                label: 'Nom',
                render: (customer) => (
                  <>
                    <a href={customer.url}>{customer.name}</a>
                    {customer.catchAll && <small className="ui-xp-sub">Fourre-tout, à répartir</small>}
                  </>
                ),
              },
              { key: 'email', label: 'Email', render: (customer) => customer.email ?? '—' },
              { key: 'type', label: 'Type', mobile: 'bare', render: (customer) => <Badge>{customer.type}</Badge> },
              { key: 'stays', label: 'Séjours', align: 'right', sortKey: 'stays', render: (customer) => customer.staysCount },
              { key: 'upcoming', label: 'À venir', align: 'right', render: (customer) => customer.upcomingCount },
            ]}
          />
        </section>
        <Pagination page={page} pages={pages} total={total} perPage={perPage} hrefFor={(wanted) => address({ page: wanted })} />
      </div>
    </>
  )
}
