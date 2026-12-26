// Prévoir un rassemblement ou le modifier. Son type donne ses horaires
// habituels ; ses pôles sont facultatifs (aucun : il est transversal).
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import {
  Button,
  ChoiceField,
  DateField,
  FormActions,
  FormErrors,
  MultiChoiceField,
  PageHeader,
  RichTextEditor,
  TextField,
  UnsavedGuard,
  type ChoiceOption,
  type EditorUrls,
  type SelectOption,
} from '../ui'
import { usualTimes } from './usual_times'

export type CategoryChoice = ChoiceOption & { startsAt: string | null; minutes: number | null }

export type GatheringFormProps = {
  gathering: {
    name: string
    gatheringCategoryId: string
    location: string
    startsAtDate: string
    startsAtTime: string
    endsAtDate: string
    endsAtTime: string
    teamIds: string[]
    notesHtml: string
  }
  title: string | null
  categories: CategoryChoice[]
  teams: SelectOption[]
  editor: EditorUrls
  // Pas encore de fiche pour un nouveau rassemblement.
  urls: { index: string; show: string | null; submit: string }
}

const LABELS = {
  name: 'Nom',
  gatheringCategoryId: 'Type de rassemblement',
  location: 'Lieu',
  startsAtDate: 'Du',
  startsAtTime: 'À partir de',
  endsAtDate: 'Au',
  endsAtTime: 'Jusqu’à',
  teamIds: 'Pôles concernés',
  base: 'Le rassemblement',
}

export function GatheringForm({ gathering, title, categories, teams, editor, urls }: GatheringFormProps) {
  const { notesHtml, ...fields } = gathering
  const form = useForm({ ...fields, notes: notesHtml })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const heading = urls.show ? 'Modifier le rassemblement' : 'Nouveau rassemblement'

  const set = (change: Partial<typeof data>) => {
    form.setData((current) => ({ ...current, ...change }))
    form.clearErrors(...(Object.keys(change) as (keyof typeof data)[]))
  }

  // Un nouveau rassemblement prend les horaires habituels de son type.
  const chooseCategory = (id: string) => {
    const category = categories.find(({ value }) => value === id)
    set({ gatheringCategoryId: id, ...(urls.show || !category ? {} : usualTimes(category, data.startsAtDate)) })
  }

  // La fin suit le début tant qu'elle n'a pas sa propre date.
  const chooseStart = (date: string) => set({ startsAtDate: date, ...(data.endsAtDate === '' || data.endsAtDate === data.startsAtDate || data.endsAtDate < date ? { endsAtDate: date } : {}) })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const missing: Record<string, string> = {}
    if (!data.gatheringCategoryId) missing.gatheringCategoryId = 'Choisis le type de rassemblement.'
    if (!data.startsAtDate) missing.startsAtDate = 'Donne le jour du début.'
    if (!data.endsAtDate) missing.endsAtDate = 'Donne le jour de la fin.'
    else if (`${data.endsAtDate} ${data.endsAtTime}` < `${data.startsAtDate} ${data.startsAtTime}`) missing.endsAtDate = 'La fin vient après le début.'
    form.clearErrors()
    if (Object.keys(missing).length > 0) return form.setError(missing as never)
    form.transform((all) => ({
      gathering: {
        name: all.name,
        gathering_category_id: all.gatheringCategoryId,
        location: all.location,
        starts_at_date: all.startsAtDate,
        starts_at_time: all.startsAtTime,
        ends_at_date: all.endsAtDate,
        ends_at_time: all.endsAtTime,
        team_ids: all.teamIds,
        notes: all.notes,
      },
    }))
    form.submit(urls.show ? 'patch' : 'post', urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title={heading} />
      <PageHeader
        crumbs={[{ label: 'Rassemblements', href: urls.index }, ...(urls.show && title ? [{ label: title, href: urls.show }] : []), { label: heading }]}
        title={heading}
      />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <ChoiceField
          label={LABELS.gatheringCategoryId}
          options={categories}
          value={data.gatheringCategoryId}
          error={errors.gatheringCategoryId}
          onChange={chooseCategory}
        />
        <TextField
          label={LABELS.name}
          hint="Facultatif : sans nom, il porte celui de son type et sa date."
          autoComplete="off"
          value={data.name}
          error={errors.name}
          onChange={(event) => set({ name: event.target.value })}
        />
        <div className="ui-form-row">
          <DateField label={LABELS.startsAtDate} value={data.startsAtDate} error={errors.startsAtDate} onChange={(event) => chooseStart(event.target.value)} />
          <TextField type="time" label={LABELS.startsAtTime} value={data.startsAtTime} onChange={(event) => set({ startsAtTime: event.target.value })} />
          <DateField label={LABELS.endsAtDate} value={data.endsAtDate} error={errors.endsAtDate} onChange={(event) => set({ endsAtDate: event.target.value })} />
          <TextField type="time" label={LABELS.endsAtTime} value={data.endsAtTime} onChange={(event) => set({ endsAtTime: event.target.value })} />
        </div>
        <TextField
          label={LABELS.location}
          hint="La salle commune, le verger, en visio…"
          autoComplete="off"
          value={data.location}
          error={errors.location}
          onChange={(event) => set({ location: event.target.value })}
        />
        {teams.length > 0 && (
          <MultiChoiceField
            label={LABELS.teamIds}
            hint="Aucun pôle : le rassemblement est transversal, il concerne tout le collectif."
            options={teams}
            values={data.teamIds}
            onChange={(teamIds) => set({ teamIds })}
          />
        )}
        <div className="ui-field">
          <span className="ui-label">Notes</span>
          <RichTextEditor label="Notes" initialHtml={notesHtml} onChange={(html) => form.setData('notes', html)} {...editor} />
        </div>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {urls.show ? 'Enregistrer' : 'Prévoir le rassemblement'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.show ?? urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
