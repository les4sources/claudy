// Modifier une action : à qui, pour quand, où elle en est, ses notes.
// Rendu par `TasksController#edit` (`Projects::PageProps`).
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import type { Linked, Person } from '../../components/projects/types'
import { Button, ChoiceField, DateField, FormActions, FormErrors, PageHeader, PeoplePicker, RichTextEditor, TextField, UnsavedGuard, type EditorUrls, type SelectOption } from '../../components/ui'

export type Props = {
  task: { name: string; humanIds: number[]; dueDate: string; status: string; descriptionHtml: string }
  project: Linked | null
  people: Person[]
  statuses: SelectOption[]
  editor: EditorUrls
  urls: { projects: string; show: string }
}

const LABELS = { name: 'Quoi', dueDate: 'Échéance', status: 'Où elle en est', base: 'L’action' }

export default function Edit({ task, project, people, statuses, editor, urls }: Props) {
  const { descriptionHtml, ...fields } = task
  const form = useForm({ ...fields, description: descriptionHtml })
  const errors = form.errors as Record<string, string | undefined>

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.clearErrors()
    if (!form.data.name.trim()) return form.setError('name', 'Écris ce qu’il y a à faire.')
    form.transform((data) => ({
      task: { name: data.name, human_ids: data.humanIds, due_date: data.dueDate, status: data.status, description: data.description },
    }))
    form.patch(urls.show, { preserveScroll: true })
  }

  return (
    <>
      <Head title={`Modifier ${task.name}`} />
      <PageHeader crumbs={[{ label: 'Projets', href: urls.projects }, ...(project ? [{ label: project.name, href: project.url }] : []), { label: task.name, href: urls.show }, { label: 'Modifier' }]} title="Modifier l’action" />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <TextField label={LABELS.name} autoComplete="off" value={form.data.name} error={errors.name} onChange={(event) => form.setData('name', event.target.value)} />
        <PeoplePicker label="Confiée à" multiple people={people} selected={form.data.humanIds} onChange={(ids) => form.setData('humanIds', ids)} />
        <ChoiceField label={LABELS.status} options={statuses} value={form.data.status} error={errors.status} onChange={(value) => form.setData('status', value)} />
        <DateField label={LABELS.dueDate} hint="Facultatif." value={form.data.dueDate} error={errors.dueDate} onChange={(event) => form.setData('dueDate', event.target.value)} />
        <div className="ui-field">
          <span className="ui-label">Notes</span>
          <RichTextEditor label="Notes" initialHtml={descriptionHtml} onChange={(html) => form.setData('description', html)} {...editor} />
        </div>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.show}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
