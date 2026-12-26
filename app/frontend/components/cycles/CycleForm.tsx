import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, DateField, FormActions, FormErrors, PageHeader, TextField, UnsavedGuard } from '../ui'

export type CycleFormProps = {
  cycle: { name: string; startDate: string; endDate: string }
  // Pas encore de bilan pour un nouveau cycle.
  urls: { home: string; index: string; show: string | null; submit: string }
}

const LABELS = { name: 'Nom', startDate: 'Premier jour', endDate: 'Dernier jour', base: 'Le cycle' }

export function CycleForm({ cycle, urls }: CycleFormProps) {
  const form = useForm(cycle)
  const errors = form.errors as Record<string, string | undefined>
  const heading = urls.show ? 'Modifier le cycle' : 'Nouveau cycle'

  const set = (field: keyof typeof cycle, value: string) => {
    form.setData((data) => ({ ...data, [field]: value }))
    form.clearErrors(field)
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const { name, startDate, endDate } = form.data
    const missing: Record<string, string> = {}
    if (!name.trim()) missing.name = 'Donne un nom au cycle.'
    if (!startDate) missing.startDate = 'Choisis le premier jour.'
    if (!endDate) missing.endDate = 'Choisis le dernier jour.'
    else if (endDate < startDate) missing.endDate = 'Il vient après le premier jour.'
    form.clearErrors()
    if (Object.keys(missing).length > 0) return form.setError(missing as never)
    form.transform((data) => ({ cycle: { name: data.name, start_date: data.startDate, end_date: data.endDate } }))
    form.submit(urls.show ? 'patch' : 'post', urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title={heading} />
      <PageHeader crumbs={[{ label: 'Cycles', href: urls.home }, { label: 'Tous les cycles', href: urls.index }, { label: heading }]} title={heading} />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <TextField label={LABELS.name} autoComplete="off" value={form.data.name} error={errors.name} onChange={(event) => set('name', event.target.value)} />
        <DateField label={LABELS.startDate} value={form.data.startDate} error={errors.startDate} onChange={(event) => set('startDate', event.target.value)} />
        <DateField label={LABELS.endDate} value={form.data.endDate} error={errors.endDate} onChange={(event) => set('endDate', event.target.value)} />
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {urls.show ? 'Enregistrer' : 'Créer le cycle'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
