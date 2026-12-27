// Une entité juridique et son régime TVA (`Settings::LegalEntityProps`).
import { CheckboxField, ChoiceField, FormSection, TextField, type SelectOption } from '../ui'
import { RecordForm, type RecordShell } from './RecordForm'

export type LegalEntityFormProps = RecordShell & {
  entity: { name: string; form: string; vatRegime: string; vatNumber: string; active: boolean }
  forms: SelectOption[]
  vatRegimes: SelectOption[]
}

const LABELS = { name: 'Nom', form: 'Forme', vatRegime: 'Régime TVA', vatNumber: 'Numéro de TVA' }

export function LegalEntityForm({ entity, forms, vatRegimes, ...shell }: LegalEntityFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Entités juridiques"
      title={shell.persisted ? entity.name : 'Nouvelle entité juridique'}
      initial={entity}
      labels={LABELS}
      check={(data) => ({ name: data.name.trim() ? undefined : 'Donne un nom à cette entité.' })}
      payload={(data) => ({ legal_entity: { name: data.name, form: data.form, vat_regime: data.vatRegime, vat_number: data.vatNumber, active: data.active } })}
      submitLabel="Ajouter l’entité"
    >
      {({ data, errors, set, bind }) => (
        <FormSection title="L’entité">
          <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
          <ChoiceField label={LABELS.form} options={forms} value={data.form} error={errors.form} onChange={(form) => set({ form })} />
          <ChoiceField label={LABELS.vatRegime} options={vatRegimes} value={data.vatRegime} error={errors.vatRegime} onChange={(vatRegime) => set({ vatRegime })} />
          <TextField label={LABELS.vatNumber} {...bind('vatNumber')} />
          <CheckboxField label="Active" checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
        </FormSection>
      )}
    </RecordForm>
  )
}
