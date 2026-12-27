// Un produit : son stock, son prix, sa présentation (`Settings::ProductProps`).
import { centsToInput } from '../../utils/money'
import { FormSection, MoneyField, TextField, type EditorUrls } from '../ui'
import { DescriptionField, priceError, priceParam } from './fields'
import { RecordForm, type RecordShell } from './RecordForm'

export type ProductFormProps = RecordShell & {
  product: { name: string; stock: string; priceCents: number | null; descriptionHtml: string }
  editor: EditorUrls
}

const LABELS = { name: 'Nom', stock: 'Stock', price: 'Prix par pièce' }

export function ProductForm({ product, editor, ...shell }: ProductFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Produits"
      title={shell.persisted ? product.name : 'Nouveau produit'}
      initial={{ name: product.name, stock: product.stock, price: centsToInput(product.priceCents), description: product.descriptionHtml }}
      labels={LABELS}
      check={(data) => ({ name: data.name.trim() ? undefined : 'Donne un nom à ce produit.', price: priceError(data.price, { required: true }) })}
      payload={(data) => ({ product: { ...data, price: priceParam(data.price) } })}
      submitLabel="Ajouter le produit"
      remove={{ title: `Supprimer le produit « ${product.name} » ?`, confirmLabel: 'Supprimer le produit' }}
    >
      {({ set, bind }) => (
        <FormSection title="Le produit">
          <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
          <div className="ui-form-row">
            <MoneyField label={LABELS.price} {...bind('price')} />
            <TextField label={LABELS.stock} type="number" min={-1} {...bind('stock')} />
          </div>
          <DescriptionField label="Présentation" html={product.descriptionHtml} editor={editor} onChange={(description) => set({ description })} />
        </FormSection>
      )}
    </RecordForm>
  )
}
