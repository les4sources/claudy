// Les rôles du jour et qui peut les prendre. Rendu par `RolesController#index`
// (`Settings::RoleProps`).
import { RecordList, RecordName } from '../../components/settings/RecordList'
import { AvatarStack, type AvatarPerson } from '../../components/ui'

export type Props = { roles: { id: number; name: string; url: string; people: (AvatarPerson & { id: number })[] }[]; newUrl: string }

export default function Index({ roles, newUrl }: Props) {
  return (
    <RecordList
      title="Rôles"
      phrase="Les rôles du jour, et qui peut les prendre."
      newLabel="Nouveau rôle"
      newUrl={newUrl}
      rows={roles}
      empty="Pas encore de rôle."
      columns={[
        { key: 'name', label: 'Rôle', render: (role) => <RecordName {...role} /> },
        { key: 'people', label: 'Qui peut le prendre', mobile: 'bare', render: ({ people }) => (people.length > 0 ? <AvatarStack people={people} /> : <span className="ui-muted">Personne</span>) },
      ]}
    />
  )
}
