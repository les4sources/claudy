// Fusionner deux fiches du même client, premier temps : laquelle garder.
// Rendu par `CustomersController#merge` (`Customers::PageProps`).
import { Head } from '@inertiajs/react'

import { Button, Card, Empty, FilterBar, PageHeader, Row, Rows, SearchFilter } from '../../components/ui'
import type { Customer } from './index'

export type Props = {
  customer: Customer
  query: string
  candidates: (Customer & { url: string })[]
  urls: { index: string; show: string }
}

export default function Merge({ customer, query, candidates, urls }: Props) {
  return (
    <>
      <Head title={`Fusionner ${customer.name}`} />
      <PageHeader
        crumbs={[{ label: 'Clients', href: urls.index }, { label: customer.name, href: urls.show }, { label: 'Fusionner' }]}
        title={`Fusionner ${customer.name}`}
        phrase="Choisis la fiche à garder : elle reçoit tous ses séjours."
      />
      <div className="ui-stack">
        <FilterBar label="Chercher la fiche à garder">
          <SearchFilter value={query} label="Chercher un client" placeholder="Nom, organisation, email, téléphone…" />
        </FilterBar>
        <Card title="La fiche à garder" sub={query ? undefined : 'Les dernières créées ; cherche pour voir les autres.'}>
          {candidates.length === 0 && <Empty>Personne à ce nom. Essaie avec une partie du nom ou l’email.</Empty>}
          <Rows>
            {candidates.map((candidate) => (
              <Row
                key={candidate.id}
                title={candidate.name}
                sub={[[candidate.email, candidate.type].filter(Boolean).join(' · ')]}
                aside={
                  <Button small href={candidate.url} aria-label={`Garder ${candidate.name}`}>
                    Garder celle-ci
                  </Button>
                }
              />
            ))}
          </Rows>
        </Card>
      </div>
    </>
  )
}
