// Rendu par `ServicesController#index` (`Settings::ServiceProps`).
import { RecordList, RecordName } from '../../components/settings/RecordList'
import { Money } from '../../components/ui'

export type Props = {
  services: { id: number; name: string; url: string; photoUrl: string | null; provider: string | null; priceCents: number | null }[]
  newUrl: string
}

export default function Index({ services, newUrl }: Props) {
  return (
    <RecordList
      title="Services"
      phrase="Les services annexes qu’on ajoute à un séjour."
      newLabel="Nouveau service"
      newUrl={newUrl}
      rows={services}
      empty="Pas encore de service."
      columns={[
        { key: 'name', label: 'Nom', render: (service) => <RecordName {...service} /> },
        { key: 'provider', label: 'Fournisseur·euse', render: ({ provider }) => provider ?? '—' },
        { key: 'price', label: 'Prix', align: 'right', mobile: 'aside', render: ({ priceCents }) => (priceCents === null ? '—' : <Money cents={priceCents} />) },
      ]}
    />
  )
}
