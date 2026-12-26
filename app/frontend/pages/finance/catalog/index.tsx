// LE CATALOGUE : ce qui se vend au bar et au cellier, avec son prix en vigueur.
// Rendu par `Finance::CatalogController#index` (`Catalog::PageProps`).
import { Head } from '@inertiajs/react'

import { ItemsTable } from '../../../components/catalog/ItemsTable'
import type { CatalogItem } from '../../../components/catalog/types'
import { Button, Disclosure, Empty, FilterBar, Icon, Menu, PageHeader, SearchFilter, Segmented, type Segment } from '../../../components/ui'

export type Props = {
  items: CatalogItem[]
  inactiveItems: CatalogItem[]
  query: string
  channels: Segment[]
  urls: { new: string; barSheet: string; memberList: string; publicList: string }
}

// Une page faite pour le papier s'ouvre à côté.
const print = (url: string) => window.open(url, '_blank', 'noopener')

export default function Index({ items, inactiveItems, query, channels, urls }: Props) {
  return (
    <>
      <Head title="Catalogue" />
      <PageHeader
        title="Catalogue"
        phrase={items.length > 0 ? `${items.length} article${items.length > 1 ? 's' : ''} en vente.` : undefined}
        actions={
          <>
            <Menu
              label="Imprimer"
              items={[
                { label: 'Fiche du bar du mois', onSelect: () => print(urls.barSheet) },
                { label: 'Prix sourciers', onSelect: () => print(urls.memberList) },
                { label: 'Prix publics', onSelect: () => print(urls.publicList) },
              ]}
            >
              <span className="ui-cat-print">
                <Icon name="files" size={16} /> Imprimer
              </span>
            </Menu>
            <Button variant="primary" icon="plus" href={urls.new}>
              Nouvel article
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <Segmented label="Canal" items={channels} />
        <FilterBar>
          <SearchFilter value={query} label="Chercher un article" placeholder="Nom de l’article…" />
        </FilterBar>
        <section className="ui-card ui-list-card" aria-label="Les articles en vente">
          {items.length === 0 ? (
            <Empty title="Aucun article ici">Crée un article, puis pose-lui un premier palier de prix.</Empty>
          ) : (
            <ItemsTable caption="Les articles en vente" items={items} />
          )}
        </section>
        {inactiveItems.length > 0 && (
          <Disclosure summary="Articles inactifs" count={inactiveItems.length} open={items.length === 0}>
            <ItemsTable caption="Les articles inactifs" items={inactiveItems} />
          </Disclosure>
        )}
      </div>
    </>
  )
}
