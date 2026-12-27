// Un rôle du jour et les personnes à qui on peut l'attribuer (`Settings::RoleProps`).
import { FormSection, PeoplePicker, TextField, type AvatarPerson } from '../ui'
import { RecordForm, type RecordShell } from './RecordForm'

export type RoleFormProps = RecordShell & {
  role: { name: string; roleTeam: number[] }
  people: (AvatarPerson & { id: number })[]
}

const LABELS = { name: 'Libellé du rôle' }

export function RoleForm({ role, people, ...shell }: RoleFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Rôles"
      title={shell.persisted ? role.name : 'Nouveau rôle'}
      initial={role}
      labels={LABELS}
      check={(data) => ({ name: data.name.trim() ? undefined : 'Donne un nom à ce rôle.' })}
      payload={(data) => ({ role: { name: data.name, role_team: data.roleTeam } })}
      submitLabel="Ajouter le rôle"
      remove={{ title: `Supprimer le rôle « ${role.name} » ?`, text: 'Il ne pourra plus être attribué.', confirmLabel: 'Supprimer le rôle' }}
    >
      {({ data, set, bind }) => (
        <FormSection title="Le rôle" hint="Un rôle du jour, comme la veille. Ce que chaque compte peut ouvrir dans Claudy se règle dans Accès.">
          <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
          <div className="ui-field">
            <PeoplePicker label="Qui peut le prendre" multiple people={people} selected={data.roleTeam} onChange={(roleTeam) => set({ roleTeam })} />
            <p className="ui-hint">Seules les personnes dont la gestion des rôles est activée, dans Équipe, sont proposées.</p>
          </div>
        </FormSection>
      )}
    </RecordForm>
  )
}
