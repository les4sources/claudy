// Rendu par `ProductsController#index` (`Settings::ProductProps`).
import { RecordList, RecordName } from '../../components/settings/RecordList'
import { Money } from '../../components/ui'

export type Props = { products: { id: number; name: string; url: string; stock: number | null; priceCents: number | null }[]; newUrl: string }

export default function Index({ products, newUrl }: Props) {
  return (
    <RecordList
      title="Produits"
      phrase="Leur prix et ce qu’il en reste."
      newLabel="Nouveau produit"
      newUrl={newUrl}
      rows={products}
      empty="Pas encore de produit."
      columns={[
        { key: 'name', label: 'Nom', render: (product) => <RecordName {...product} /> },
        { key: 'stock', label: 'Stock', align: 'right', render: ({ stock }) => stock ?? '—' },
        { key: 'price', label: 'Prix', align: 'right', mobile: 'aside', render: ({ priceCents }) => (priceCents === null ? '—' : <Money cents={priceCents} />) },
      ]}
    />
  )
}
