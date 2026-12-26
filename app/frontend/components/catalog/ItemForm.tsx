import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import {
  Button,
  CheckboxField,
  ChoiceField,
  FormActions,
  FormErrors,
  FormSection,
  SearchableSelect,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

export type ItemFormProps = {
  item: { name: string; channel: string; consignorId: string; unit: string; category: string; reference: string; active: boolean }
  channels: SelectOption[]
  units: SelectOption[]
  consignors: SelectOption[]
  craftChannel: string
  urls: { index: string; show: string | null }
}

const LABELS = { name: 'Nom', channel: 'Canal', consignorId: 'Artisan', unit: 'Unité', category: 'Catégorie', reference: 'Référence fournisseur' }

// Un article du catalogue. Son prix se pose ensuite, en palier daté, sur sa fiche.
export function ItemForm({ item, channels, units, consignors, craftChannel, urls }: ItemFormProps) {
  const form = useForm(item)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const craft = data.channel === craftChannel
  const set = (change: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...change }))
    form.clearErrors(...(Object.keys(change) as (keyof typeof data)[]))
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform(({ consignorId, ...all }) => ({
      // Un artisan ne se pose que sur un article d'artisanat.
      catalog_item: { ...all, active: all.active ? '1' : '0', consignor_id: craft ? consignorId : '' },
    }))
    if (urls.show) form.patch(urls.show, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="L’article">
          <TextField
            label={LABELS.name}
            required
            value={data.name}
            error={errors.name}
            placeholder="Moinette, avoine bio…"
            onChange={(event) => set({ name: event.target.value })}
          />
          <ChoiceField label={LABELS.channel} options={channels} value={data.channel} error={errors.channel} onChange={(channel) => set({ channel })} />
          {craft && (
            <SearchableSelect
              label={LABELS.consignorId}
              required
              clearable
              options={consignors}
              value={data.consignorId}
              error={errors.consignorId}
              placeholder="Chercher un artisan…"
              hint="Le prix de vente se pose ensuite en palier ; la commission des 4 Sources se lit sur la fiche de l’artisan."
              onChange={(consignorId) => set({ consignorId })}
            />
          )}
          <ChoiceField label={LABELS.unit} options={units} value={data.unit} error={errors.unit} onChange={(unit) => set({ unit })} />
        </FormSection>
        <FormSection title="Le ranger">
          <TextField
            label={LABELS.category}
            value={data.category}
            error={errors.category}
            placeholder="Bières, vracs secs…"
            hint="Elle regroupe les articles sur les listes imprimées."
            onChange={(event) => set({ category: event.target.value })}
          />
          <TextField label={LABELS.reference} value={data.reference} error={errors.reference} onChange={(event) => set({ reference: event.target.value })} />
          <CheckboxField
            label="Article actif"
            hint="Un article inactif reste dans l’historique et sur les écritures passées, mais disparaît des listes imprimées."
            checked={data.active}
            onChange={(event) => set({ active: event.target.checked })}
          />
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {urls.show ? 'Enregistrer' : 'Créer l’article'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.show ?? urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
