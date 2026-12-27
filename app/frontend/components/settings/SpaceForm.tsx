// Un espace (salle, terrain) et sa place au calendrier (`Settings::SpaceProps`).
import { FormSection, TextArea, TextField } from '../ui'
import { RecordForm, type RecordShell } from './RecordForm'

export type SpaceFormProps = RecordShell & {
  space: { name: string; code: string; description: string; capacity: string; position: string }
}

const LABELS = { name: 'Nom', code: 'Code', description: 'Description', capacity: 'Capacité, en nombre de groupes', position: 'Position' }

export function SpaceForm({ space, ...shell }: SpaceFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Espaces"
      title={shell.persisted ? space.name : 'Nouvel espace'}
      initial={space}
      labels={LABELS}
      check={(data) => ({
        name: data.name.trim() ? undefined : 'Donne un nom à cet espace.',
        capacity: Number(data.capacity) >= 1 ? undefined : 'Écris un nombre, à partir de 1.',
      })}
      payload={(data) => ({ space: data })}
      submitLabel="Ajouter l’espace"
      remove={{ title: `Supprimer l’espace « ${space.name} » ?`, text: 'Il ne pourra plus être réservé.', confirmLabel: 'Supprimer l’espace' }}
    >
      {({ bind }) => (
        <>
          <FormSection title="L’espace">
            <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
            <TextArea label={LABELS.description} rows={3} {...bind('description')} />
          </FormSection>
          <FormSection title="Au calendrier">
            <TextField label={LABELS.capacity} type="number" min={1} hint="1 pour un espace qu’un seul groupe occupe (une salle), plus pour plusieurs groupes à la fois (le camping)." {...bind('capacity')} />
            <div className="ui-form-row">
              <TextField label={LABELS.code} hint="L’abréviation affichée, comme « BOIS »." {...bind('code')} />
              <TextField label={LABELS.position} type="number" min={0} hint="Le plus petit nombre s’affiche en premier." {...bind('position')} />
            </div>
          </FormSection>
        </>
      )}
    </RecordForm>
  )
}
