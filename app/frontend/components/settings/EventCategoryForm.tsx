// Un type d'événements : sa pastille dans Claudy, son pôle sur le site
// (`Settings::EventCategoryProps`).
import { ChoiceField, FormSection, TextField, type SelectOption } from '../ui'
import { RecordForm, type RecordShell } from './RecordForm'

export type EventCategoryFormProps = Omit<RecordShell, 'urls'> & {
  category: { name: string; color: string; pole: string; slug: string | null }
  poles: SelectOption[]
  urls: RecordShell['urls'] & { events: string }
}

const LABELS = { name: 'Nom', color: 'Couleur', pole: 'Pôle de la charte', slug: 'Identifiant sur le site' }

export function EventCategoryForm({ category, poles, ...shell }: EventCategoryFormProps) {
  return (
    <RecordForm
      {...shell}
      trail={[{ label: 'Événements', href: shell.urls.events }]}
      section="Types"
      title={shell.persisted ? category.name : 'Nouveau type d’événements'}
      initial={{ name: category.name, color: category.color, pole: category.pole }}
      labels={LABELS}
      check={(data) => ({ name: data.name.trim() ? undefined : 'Donne un nom à ce type.' })}
      payload={(data) => ({ event_category: data })}
      submitLabel="Ajouter le type"
      remove={{ title: `Supprimer le type « ${category.name} » ?`, text: 'Ses événements restent, sans type.', confirmLabel: 'Supprimer le type' }}
    >
      {({ data, errors, set, bind }) => (
        <>
          <FormSection title="Dans Claudy">
            <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
            <TextField type="color" className="ui-set-color" label={LABELS.color} hint="Sa pastille ici, et sa couleur sur le site quand aucun pôle n’est choisi." {...bind('color')} />
          </FormSection>
          <FormSection title="Sur le site" hint="Le pôle donne la couleur et le pictogramme des cartes d’événements sur les4sources.be.">
            <ChoiceField label={LABELS.pole} options={[{ value: '', label: 'Aucun' }, ...poles]} value={data.pole} error={errors.pole} onChange={(pole) => set({ pole })} />
            {category.slug && (
              <p>
                Identifiant : <code>{category.slug}</code>
              </p>
            )}
          </FormSection>
        </>
      )}
    </RecordForm>
  )
}
