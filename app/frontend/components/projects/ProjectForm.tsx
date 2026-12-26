// Lancer un projet ou le modifier. Chaque projet appartient à un pôle (Michael,
// 2026-10-19) : c'est depuis la page du pôle qu'on suit ses projets.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, ChoiceField, DateField, FormActions, FormErrors, PageHeader, PeoplePicker, RichTextEditor, SearchableSelect, TextField, UnsavedGuard, type EditorUrls, type SelectOption } from '../ui'
import type { Person } from './types'

export type ProjectFormProps = {
  project: { name: string; teamId: string; humanId: string; status: string; dueDate: string; descriptionHtml: string }
  teams: SelectOption[]
  people: Person[]
  statuses: SelectOption[]
  editor: EditorUrls
  // Pas encore de fiche pour un nouveau projet.
  urls: { index: string; show: string | null; submit: string }
}

const LABELS = { name: 'Nom', team: 'Pôle', human: 'Porteur·euse', status: 'Où il en est', dueDate: 'Échéance', base: 'Le projet' }

export function ProjectForm({ project, teams, people, statuses, editor, urls }: ProjectFormProps) {
  const { descriptionHtml, teamId, humanId, ...fields } = project
  const form = useForm({ ...fields, team: teamId, human: humanId, description: descriptionHtml })
  const errors = form.errors as Record<string, string | undefined>
  const heading = urls.show ? 'Modifier le projet' : 'Nouveau projet'

  const set = (field: 'name' | 'team' | 'human' | 'status' | 'dueDate', value: string) => {
    form.setData((data) => ({ ...data, [field]: value }))
    form.clearErrors(field)
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const { data } = form
    const missing: Record<string, string> = {}
    if (!data.name.trim()) missing.name = 'Donne un nom au projet.'
    if (!data.team) missing.team = 'Choisis son pôle.'
    if (!data.human) missing.human = 'Choisis qui le porte.'
    form.clearErrors()
    if (Object.keys(missing).length > 0) return form.setError(missing as never)
    form.transform((all) => ({
      project: { name: all.name, team_id: all.team, human_id: all.human, status: all.status, due_date: all.dueDate, description: all.description },
    }))
    form.submit(urls.show ? 'patch' : 'post', urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title={heading} />
      <PageHeader crumbs={[{ label: 'Projets', href: urls.index }, ...(urls.show ? [{ label: project.name, href: urls.show }] : []), { label: heading }]} title={heading} />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <TextField label={LABELS.name} autoComplete="off" value={form.data.name} error={errors.name} onChange={(event) => set('name', event.target.value)} />
        <SearchableSelect label={LABELS.team} placeholder="Chercher un pôle…" options={teams} value={form.data.team} error={errors.team} onChange={(value) => set('team', value)} />
        <div>
          <PeoplePicker label={LABELS.human} people={people} selected={form.data.human ? [Number(form.data.human)] : []} onChange={([id]) => set('human', id ? String(id) : '')} />
          {errors.human && (
            <p className="ui-error" role="alert">
              {errors.human}
            </p>
          )}
        </div>
        <ChoiceField label={LABELS.status} options={statuses} value={form.data.status} error={errors.status} onChange={(value) => set('status', value)} />
        <DateField label={LABELS.dueDate} hint="Facultatif." value={form.data.dueDate} error={errors.dueDate} onChange={(event) => set('dueDate', event.target.value)} />
        <div className="ui-field">
          <span className="ui-label">De quoi il s’agit</span>
          <RichTextEditor label="De quoi il s’agit" initialHtml={descriptionHtml} onChange={(html) => form.setData('description', html)} {...editor} />
        </div>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {urls.show ? 'Enregistrer' : 'Lancer le projet'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.show ?? urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
