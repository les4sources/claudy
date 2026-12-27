// Un objet à louer (`Settings::RentalItemProps`).
import { centsToInput } from '../../utils/money'
import { FormSection, MoneyField, TextField, type EditorUrls } from '../ui'
import { DescriptionField, PhotoField, priceError, priceParam } from './fields'
import { RecordForm, type RecordShell } from './RecordForm'

export type RentalItemFormProps = RecordShell & {
  rentalItem: { name: string; stock: string; priceCents: number | null; photoUrl: string | null; descriptionHtml: string }
  editor: EditorUrls
}

const LABELS = { name: 'Nom de l’objet', stock: 'Stock', price: 'Prix par jour', photo: 'Photo' }

export function RentalItemForm({ rentalItem, editor, ...shell }: RentalItemFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Objets à louer"
      title={shell.persisted ? rentalItem.name : 'Nouvel objet à louer'}
      initial={{ name: rentalItem.name, stock: rentalItem.stock, price: centsToInput(rentalItem.priceCents), description: rentalItem.descriptionHtml, photo: null as File | null }}
      labels={LABELS}
      check={(data) => ({ name: data.name.trim() ? undefined : 'Donne un nom à cet objet.', price: priceError(data.price, { required: true }) })}
      payload={({ photo, ...data }) => ({ rental_item: { ...data, price: priceParam(data.price), ...(photo && { photo }) } })}
      submitLabel="Ajouter l’objet"
      remove={{ title: `Supprimer l’objet « ${rentalItem.name} » ?`, confirmLabel: 'Supprimer l’objet' }}
    >
      {({ data, errors, set, bind }) => (
        <FormSection title="L’objet">
          <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
          <div className="ui-form-row">
            <MoneyField label={LABELS.price} {...bind('price')} />
            <TextField label={LABELS.stock} type="number" min={-1} {...bind('stock')} />
          </div>
          <PhotoField current={rentalItem.photoUrl} file={data.photo} error={errors.photo} onFile={(photo) => set({ photo })} />
          <DescriptionField label="Présentation" html={rentalItem.descriptionHtml} editor={editor} onChange={(description) => set({ description })} />
        </FormSection>
      )}
    </RecordForm>
  )
}
