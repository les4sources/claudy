// Les produits qui font la liste de courses des buffets et des apéros. Rendu par
// `Kitchen::ProductsController#index` (`Settings::KitchenProductProps`).
import { Head, Link } from '@inertiajs/react'

import { KitchenTabs } from '../../../components/settings/KitchenTabs'
import { ActionButton, Empty, PageHeader, Status, Table } from '../../../components/ui'

export type Props = {
  products: { id: number; name: string; note: string | null; active: boolean; quantities: { kind: string; quantity: string }[]; editUrl: string; url: string }[]
  urls: { index: string; new: string; settings: string }
}

export default function Index({ products, urls }: Props) {
  return (
    <>
      <Head title="Produits du buffet" />
      <PageHeader
        title="Cuisine"
        phrase="Ces produits font la liste de courses des buffets et des apéros."
        actions={
          <Link className="ui-btn ui-btn-p" href={urls.new}>
            Nouveau produit
          </Link>
        }
      />
      <KitchenTabs current="products" settings={urls.settings} products={urls.index} />
      <section className="ui-card ui-list-card" aria-label="Les produits du buffet">
        <Table
          caption="Les produits du buffet"
          rows={products}
          rowKey={(product) => product.id}
          empty={<Empty>Aucun produit pour l’instant.</Empty>}
          columns={[
            { key: 'name', label: 'Produit', render: ({ name, editUrl }) => <Link href={editUrl}>{name}</Link> },
            {
              key: 'quantities',
              label: 'Par personne',
              mobile: 'bare',
              render: ({ quantities }) => (
                <span className="ui-set-who">
                  {quantities.map(({ kind, quantity }) => (
                    <span key={kind}>
                      <b>{quantity}</b> <span className="ui-muted">{kind}</span>
                    </span>
                  ))}
                </span>
              ),
            },
            { key: 'note', label: 'Note', render: ({ note }) => note ?? '—' },
            { key: 'active', label: 'Statut', mobile: 'bare', render: ({ active }) => <Status kind={active ? 'ok' : 'off'} label={active ? 'Actif' : 'Inactif'} /> },
            {
              key: 'actions',
              label: 'Gestes',
              actions: true,
              align: 'right',
              render: ({ name, url }) => (
                <ActionButton small icon="trash" iconOnly href={url} method="delete" confirm={{ title: `Supprimer « ${name} » ?`, text: 'Il quitte les listes de courses.', confirmLabel: 'Supprimer', danger: true }}>
                  {`Supprimer ${name}`}
                </ActionButton>
              ),
            },
          ]}
        />
      </section>
    </>
  )
}
