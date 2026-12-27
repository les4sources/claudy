// Un service annexe : ce qu'il coûte, qui le fournit, où la compta le range
// (`Settings::ServiceProps`).
import { centsToInput } from '../../utils/money'
import { FormSection, MoneyField, PeoplePicker, SearchableSelect, TextField, type AvatarPerson, type EditorUrls, type SelectOption } from '../ui'
import { DescriptionField, PhotoField, priceError, priceParam } from './fields'
import { RecordForm, type RecordShell } from './RecordForm'

export type ServiceFormProps = RecordShell & {
  service: { name: string; summary: string; priceCents: number | null; generalAccountId: string; humanId: number | null; photoUrl: string | null; descriptionHtml: string }
  accounts: SelectOption[]
  people: (AvatarPerson & { id: number })[]
  editor: EditorUrls
}

const LABELS = { name: 'Nom', summary: 'Résumé', price: 'Prix', generalAccountId: 'Compte de recette', photo: 'Photo' }

export function ServiceForm({ service, accounts, people, editor, ...shell }: ServiceFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Services"
      title={shell.persisted ? service.name : 'Nouveau service'}
      initial={{
        name: service.name,
        summary: service.summary,
        price: centsToInput(service.priceCents),
        generalAccountId: service.generalAccountId,
        humanId: service.humanId,
        description: service.descriptionHtml,
        photo: null as File | null,
      }}
      labels={LABELS}
      check={(data) => ({ name: data.name.trim() ? undefined : 'Donne un nom à ce service.', price: priceError(data.price, { required: true }) })}
      payload={(data) => ({
        service: {
          name: data.name,
          summary: data.summary,
          price: priceParam(data.price),
          general_account_id: data.generalAccountId,
          human_id: data.humanId ?? '',
          description: data.description,
          ...(data.photo && { photo: data.photo }),
        },
      })}
      submitLabel="Ajouter le service"
      remove={{ title: `Supprimer le service « ${service.name} » ?`, text: 'Les séjours qui l’ont déjà gardent leur ligne.', confirmLabel: 'Supprimer le service' }}
    >
      {({ data, errors, set, bind }) => (
        <>
          <FormSection title="Le service">
            <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
            <TextField label={LABELS.summary} hint="Une phrase, sous le nom du service." {...bind('summary')} />
            <PhotoField current={service.photoUrl} file={data.photo} error={errors.photo} onFile={(photo) => set({ photo })} />
            <DescriptionField label="Présentation" html={service.descriptionHtml} editor={editor} onChange={(description) => set({ description })} />
          </FormSection>
          <FormSection title="Prix et compte">
            <div className="ui-form-row">
              <MoneyField label={LABELS.price} {...bind('price')} />
              <SearchableSelect
                label={LABELS.generalAccountId}
                options={accounts}
                value={data.generalAccountId}
                clearable
                placeholder="Services annexes (par défaut)"
                hint="Là où la compta range ce service quand il est ajouté à un séjour."
                onChange={(generalAccountId) => set({ generalAccountId })}
              />
            </div>
          </FormSection>
          <FormSection title="Qui le fournit">
            <PeoplePicker label="Fournisseur·euse" people={people} selected={data.humanId ? [data.humanId] : []} onChange={([humanId]) => set({ humanId: humanId ?? null })} />
          </FormSection>
        </>
      )}
    </RecordForm>
  )
}
