// Rendu par `RentalItemsController#index` (`Settings::RentalItemProps`).
import { RecordList, RecordName } from '../../components/settings/RecordList'
import { Money } from '../../components/ui'

export type Props = {
  rentalItems: { id: number; name: string; url: string; photoUrl: string | null; stock: number | null; priceCents: number | null }[]
  newUrl: string
}

export default function Index({ rentalItems, newUrl }: Props) {
  return (
    <RecordList
      title="Objets à louer"
      phrase="Leur prix par jour et ce qu’il en reste."
      newLabel="Nouvel objet"
      newUrl={newUrl}
      rows={rentalItems}
      empty="Pas encore d’objet à louer."
      columns={[
        { key: 'name', label: 'Objet', render: (item) => <RecordName {...item} /> },
        { key: 'stock', label: 'Stock', align: 'right', render: ({ stock }) => stock ?? '—' },
        { key: 'price', label: 'Prix par jour', align: 'right', mobile: 'aside', render: ({ priceCents }) => (priceCents === null ? '—' : <Money cents={priceCents} />) },
      ]}
    />
  )
}
