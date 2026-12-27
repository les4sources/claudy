import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, ChoiceField, DateField, FormActions, FormErrors, FormSection, UnsavedGuard, type SelectOption } from '../ui'

export type FiscalYearFormProps = {
  year: { legalEntityId: string; startsOn: string; endsOn: string }
  entities: SelectOption[]
  urls: { index: string; update: string | null }
}

const LABELS = { legalEntity: 'Structure', startsOn: 'Début', endsOn: 'Fin', base: 'L’exercice' }

// Les bornes d'un exercice. Son statut ne se choisit pas ici : il se clôture par
// sa clôture et se rouvre avec un motif.
export function FiscalYearForm({ year, entities, urls }: FiscalYearFormProps) {
  const form = useForm(year)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({ fiscal_year: { legal_entity_id: all.legalEntityId, starts_on: all.startsOn, ends_on: all.endsOn } }))
    if (urls.update) form.patch(urls.update, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="L’exercice" hint="Une année civile, sauf la première si la structure est née en cours d’année.">
          <ChoiceField label={LABELS.legalEntity} options={entities} value={data.legalEntityId} error={errors.legalEntity} onChange={(id) => form.setData('legalEntityId', id)} />
          <div className="ui-form-row">
            <DateField label={LABELS.startsOn} required value={data.startsOn} error={errors.startsOn} onChange={(event) => form.setData('startsOn', event.target.value)} />
            <DateField label={LABELS.endsOn} required value={data.endsOn} error={errors.endsOn} onChange={(event) => form.setData('endsOn', event.target.value)} />
          </div>
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
