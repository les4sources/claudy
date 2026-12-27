// Les salles et les terrains, dans l'ordre du calendrier. Rendu par
// `SpacesController#index` (`Settings::SpaceProps`).
import { RecordList, RecordName } from '../../components/settings/RecordList'
import { Badge } from '../../components/ui'

export type Props = {
  spaces: { id: number; name: string; url: string; position: number | null; description: string | null; capacity: number; shared: boolean }[]
  newUrl: string
}

export default function Index({ spaces, newUrl }: Props) {
  return (
    <RecordList
      title="Espaces"
      phrase="Les salles et les terrains, dans l’ordre du calendrier."
      newLabel="Nouvel espace"
      newUrl={newUrl}
      rows={spaces}
      empty="Pas encore d’espace."
      columns={[
        { key: 'name', label: 'Nom', render: (space) => <RecordName {...space} /> },
        { key: 'description', label: 'Description', mobile: 'bare', render: ({ description }) => description ?? '—' },
        { key: 'capacity', label: 'Capacité', mobile: 'bare', render: ({ shared, capacity }) => (shared ? <Badge tone="teal">{`${capacity} groupes à la fois`}</Badge> : 'Un groupe') },
        { key: 'position', label: 'Position', align: 'right', render: ({ position }) => position ?? '—' },
      ]}
    />
  )
}
