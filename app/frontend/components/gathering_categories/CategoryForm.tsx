// Un type de rassemblement : sa nature et sa couleur dans l'agenda, ses horaires
// habituels, et ce que propose la page de ses rassemblements.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { ActionButton, Button, CheckboxField, ChoiceField, FormActions, FormErrors, FormSection, PageHeader, TextField, UnsavedGuard, type ChoiceOption } from '../ui'

type Explained = { value: string; label: string; hint: string }

export type CategoryFormProps = {
  category: { name: string; kind: string; color: string; defaultStartTime: string; defaultDurationMinutes: string; options: string[] }
  kinds: Explained[]
  colors: ChoiceOption[]
  options: Explained[]
  persisted: boolean
  urls: { index: string; gatherings: string; submit: string }
}

const LABELS = { name: 'Nom', kind: 'Nature', color: 'Couleur', defaultStartTime: 'Heure de début', defaultDurationMinutes: 'Durée en minutes', base: 'Le type' }

export function CategoryForm({ category, kinds, colors, options, persisted, urls }: CategoryFormProps) {
  const form = useForm(category)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const heading = persisted ? category.name : 'Nouveau type'

  const set = (change: Partial<typeof data>) => {
    form.setData((current) => ({ ...current, ...change }))
    form.clearErrors(...(Object.keys(change) as (keyof typeof data)[]))
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const missing: Record<string, string> = {}
    if (!data.name.trim()) missing.name = 'Donne un nom à ce type.'
    if (!data.color) missing.color = 'Choisis sa couleur dans l’agenda.'
    form.clearErrors()
    if (Object.keys(missing).length > 0) return form.setError(missing as never)
    form.transform((all) => ({
      gathering_category: {
        name: all.name,
        kind: all.kind,
        color: all.color,
        default_start_time: all.defaultStartTime,
        default_duration_minutes: all.defaultDurationMinutes,
        ...Object.fromEntries(options.map(({ value }) => [value, all.options.includes(value)])),
      },
    }))
    form.submit(persisted ? 'patch' : 'post', urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title={heading} />
      <PageHeader
        crumbs={[{ label: 'Rassemblements', href: urls.gatherings }, { label: 'Types', href: urls.index }, { label: heading }]}
        title={heading}
        actions={
          persisted && (
            <ActionButton
              variant="ghost"
              icon="trash"
              href={urls.submit}
              method="delete"
              confirm={{ title: `Supprimer le type « ${category.name} » ?`, text: 'Il quitte les choix ; ses rassemblements le gardent.', confirmLabel: 'Supprimer le type', danger: true }}
            >
              Supprimer
            </ActionButton>
          )
        }
      />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="Dans l’agenda">
          <TextField label={LABELS.name} hint="Conseil, chantier, souper…" autoComplete="off" value={data.name} error={errors.name} onChange={(event) => set({ name: event.target.value })} />
          <ChoiceField label={LABELS.kind} options={kinds} value={data.kind} hint={kinds.find(({ value }) => value === data.kind)?.hint} error={errors.kind} onChange={(kind) => set({ kind })} />
          <ChoiceField label={LABELS.color} options={colors} value={data.color} error={errors.color} onChange={(color) => set({ color })} />
        </FormSection>
        <FormSection title="Horaires habituels" hint="Ils se posent d’eux-mêmes à la création. Laisse vide quand ils varient.">
          <div className="ui-form-row">
            <TextField type="time" label={LABELS.defaultStartTime} value={data.defaultStartTime} error={errors.defaultStartTime} onChange={(event) => set({ defaultStartTime: event.target.value })} />
            <TextField
              type="number"
              min={1}
              label={LABELS.defaultDurationMinutes}
              hint="60 pour une heure, 360 pour six heures."
              value={data.defaultDurationMinutes}
              error={errors.defaultDurationMinutes}
              onChange={(event) => set({ defaultDurationMinutes: event.target.value })}
            />
          </div>
        </FormSection>
        <FormSection title="La page d’un rassemblement" hint="Ce qu’elle propose. Une option coupée ne cache jamais ce qui a déjà été écrit.">
          {options.map(({ value, label, hint }) => (
            <CheckboxField
              key={value}
              label={label}
              hint={hint}
              checked={data.options.includes(value)}
              onChange={(event) => set({ options: event.target.checked ? [...data.options, value] : data.options.filter((other) => other !== value) })}
            />
          ))}
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {persisted ? 'Enregistrer' : 'Créer le type'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
