// La fiche d'un membre de l'équipe (`Settings::HumanProps`).
import { CheckboxField, FormSection, SearchableSelect, TextField, type EditorUrls, type SelectOption } from '../ui'
import { DescriptionField, PhotoField } from './fields'
import { RecordForm, type RecordShell } from './RecordForm'

export type HumanFormProps = RecordShell & {
  human: {
    name: string
    email: string
    phone: string
    summary: string
    iban: string
    ibanHolderName: string
    carrierPayeeId: string
    photoUrl: string | null
    descriptionHtml: string
    active: boolean
    rolesEnabled: boolean
    actionsEnabled: boolean
    // `null` : pas de compte d'accès, rien à restreindre.
    restricted: boolean | null
  }
  thirdParties: SelectOption[]
  editor: EditorUrls
}

const LABELS = {
  name: 'Nom',
  email: 'Email',
  phone: 'Téléphone mobile',
  summary: 'Résumé',
  iban: 'IBAN',
  ibanHolderName: 'Titulaire du compte',
  carrierPayeeId: 'Rémunération d’activités payée via',
  photo: 'Photo',
}
const flag = (checked: boolean) => (checked ? '1' : '0')

export function HumanForm({ human, thirdParties, editor, ...shell }: HumanFormProps) {
  const { photoUrl, descriptionHtml, ...fields } = human
  return (
    <RecordForm
      {...shell}
      section="Équipe"
      title={shell.persisted ? human.name : 'Nouveau membre de l’équipe'}
      initial={{ ...fields, description: descriptionHtml, photo: null as File | null }}
      labels={LABELS}
      check={(data) => ({ name: data.name.trim() ? undefined : 'Écris son nom.' })}
      payload={(data) => ({
        human: {
          name: data.name,
          email: data.email,
          phone: data.phone,
          summary: data.summary,
          iban: data.iban,
          iban_holder_name: data.ibanHolderName,
          carrier_payee_id: data.carrierPayeeId,
          description: data.description,
          status: data.active ? 'active' : 'inactive',
          roles_enabled: flag(data.rolesEnabled),
          actions_enabled: flag(data.actionsEnabled),
          ...(data.restricted !== null && { restricted_to_experiences: flag(data.restricted) }),
          ...(data.photo && { photo: data.photo }),
        },
      })}
      submitLabel="Ajouter à l’équipe"
      remove={{ title: `Supprimer ${human.name} de l’équipe ?`, text: 'Pour garder sa fiche sans lui laisser d’accès, décoche plutôt « Membre actif ».', confirmLabel: 'Supprimer de l’équipe' }}
    >
      {({ data, errors, set, bind }) => (
        <>
          <FormSection title="La personne">
            <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
            <div className="ui-form-row">
              <TextField type="email" label={LABELS.email} hint="Il faut une adresse pour lui créer un compte d’accès." autoComplete="off" {...bind('email')} />
              <TextField type="tel" label={LABELS.phone} hint="Composé par la ligne de garde." placeholder="0470 12 34 56" autoComplete="off" {...bind('phone')} />
            </div>
            <TextField label={LABELS.summary} {...bind('summary')} />
            <PhotoField current={photoUrl} file={data.photo} error={errors.photo} onFile={(photo) => set({ photo })} />
            <DescriptionField label="Présentation complète" html={descriptionHtml} editor={editor} onChange={(description) => set({ description })} />
          </FormSection>
          <FormSection title="Pour le ou la payer" hint="Notes de frais, batch cooking, rémunérations. L’IBAN est chiffré, et masqué sur la fiche.">
            <div className="ui-form-row">
              <TextField label={LABELS.iban} placeholder="BE68 5390 0754 7034" autoComplete="off" {...bind('iban')} />
              <TextField label={LABELS.ibanHolderName} hint="Seulement si le compte est au nom de quelqu’un d’autre, un parent par exemple." {...bind('ibanHolderName')} />
            </div>
            <SearchableSelect
              label={LABELS.carrierPayeeId}
              options={thirdParties}
              value={data.carrierPayeeId}
              clearable
              placeholder="La personne elle-même"
              hint="Ses relevés de porteur sont alors adressés à ce tiers, qui le paie."
              onChange={(carrierPayeeId) => set({ carrierPayeeId })}
            />
          </FormSection>
          <FormSection title="Accès et rôles">
            <CheckboxField label="Membre actif" hint="Décoché, la fiche reste mais la personne ne peut plus se connecter." checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
            <CheckboxField label="Peut prendre un rôle du jour" hint="La veille, le nourrissage…" checked={data.rolesEnabled} onChange={(event) => set({ rolesEnabled: event.target.checked })} />
            <CheckboxField label="Peut recevoir des actions" hint="Décoché, son nom quitte les listes « Qui » des actions." checked={data.actionsEnabled} onChange={(event) => set({ actionsEnabled: event.target.checked })} />
            {data.restricted !== null && (
              <CheckboxField label="Restreint à ses activités" hint="Son compte n’ouvre que le planning de ses activités." checked={data.restricted} onChange={(event) => set({ restricted: event.target.checked })} />
            )}
          </FormSection>
        </>
      )}
    </RecordForm>
  )
}
