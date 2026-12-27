// Un produit des buffets et des apéros, et ce qu'il en faut par personne
// (`Settings::KitchenProductProps`).
import { CheckboxField, ChoiceField, FormSection, TextField, type SelectOption } from '../ui'
import { RecordForm, type RecordShell } from './RecordForm'

export type KitchenProductFormProps = RecordShell & {
  product: { name: string; unit: string; note: string; position: string; active: boolean }
  units: SelectOption[]
  quantities: { kind: string; label: string; value: string }[]
}

const LABELS = { name: 'Nom', unit: 'Unité', note: 'Note', position: 'Position', base: 'Quantités par personne' }
const SHORT_UNITS: Record<string, string> = { g: 'g', ml: 'ml', piece: 'pièce(s)' }

export function KitchenProductForm({ product, units, quantities, ...shell }: KitchenProductFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Produits du buffet"
      title={shell.persisted ? product.name : 'Nouveau produit du buffet'}
      initial={{ ...product, quantities: quantities.map(({ value }) => value) }}
      labels={LABELS}
      check={(data) => ({
        name: data.name.trim() ? undefined : 'Donne un nom à ce produit.',
        base: data.quantities.some((value) => value.trim()) ? undefined : 'Il faut une quantité pour au moins un type de prestation.',
      })}
      payload={({ quantities: amounts, ...data }) => ({
        kitchen_product: { ...data, quantities: Object.fromEntries(quantities.map(({ kind }, index) => [kind, amounts[index]])) },
      })}
      submitLabel="Ajouter le produit"
      remove={{ title: `Supprimer « ${product.name} » ?`, text: 'Il quitte les listes de courses.', confirmLabel: 'Supprimer le produit' }}
    >
      {({ data, set, bind }) => (
        <>
          <FormSection title="Le produit">
            <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
            <ChoiceField label={LABELS.unit} options={units} value={data.unit} onChange={(unit) => set({ unit })} />
            <div className="ui-form-row">
              <TextField label={LABELS.note} hint="« boulangerie », « d’ici »…" {...bind('note')} />
              <TextField type="number" min={0} label={LABELS.position} {...bind('position')} />
            </div>
            <CheckboxField label="Actif" hint="Décoché, il ne vient plus dans les listes de courses." checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
          </FormSection>
          <FormSection title={LABELS.base} hint="Laisse vide les prestations que ce produit ne concerne pas.">
            <div className="ui-form-row">
              {quantities.map(({ kind, label }, index) => (
                <TextField
                  key={kind}
                  label={`${label} (${SHORT_UNITS[data.unit] ?? data.unit})`}
                  inputMode="decimal"
                  value={data.quantities[index]}
                  onChange={(event) => set({ quantities: data.quantities.map((value, other) => (other === index ? event.target.value : value)) })}
                />
              ))}
            </div>
          </FormSection>
        </>
      )}
    </RecordForm>
  )
}
