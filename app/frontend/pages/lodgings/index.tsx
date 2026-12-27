// Les hébergements et leur annonce Airbnb. Rendu par `LodgingsController#index`
// (`Settings::LodgingProps`).
import { RecordList, RecordName } from '../../components/settings/RecordList'
import { Status } from '../../components/ui'

export type Props = {
  lodgings: { id: number; name: string; url: string; summary: string | null; airbnb: { error: string | null; syncedAt: string | null } | null }[]
}

export default function Index({ lodgings }: Props) {
  return (
    <RecordList
      title="Hébergements"
      phrase="Relie un hébergement à son annonce Airbnb : ses réservations pas encore encodées s’affichent alors dans l’agenda, sur la ligne « Airbnb »."
      rows={lodgings}
      empty="Pas encore d’hébergement."
      columns={[
        { key: 'name', label: 'Nom', render: (lodging) => <RecordName {...lodging} /> },
        { key: 'summary', label: 'Description', mobile: 'bare', render: ({ summary }) => summary ?? '—' },
        {
          key: 'airbnb',
          label: 'Airbnb',
          render: ({ airbnb }) => {
            if (!airbnb) return '—'
            if (airbnb.error) return <Status kind="todo" label={airbnb.error} />
            return <Status kind={airbnb.syncedAt ? 'ok' : 'wait'} label={airbnb.syncedAt ? `Lu le ${airbnb.syncedAt}` : 'Pas encore lu'} />
          },
        },
      ]}
    />
  )
}
