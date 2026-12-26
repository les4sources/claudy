// Consigner une décision, telle que le collectif l'a formulée, ou la corriger.
import { Head, Link, router, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, DateField, FormActions, FormErrors, PageHeader, RichTextEditor, SearchableSelect, TextField, UnsavedGuard, type EditorUrls, type SelectOption } from '../ui'

export type DecisionFormProps = {
  decision: { title: string; summary: string; takenAt: string; bodyHtml: string; gatheringId: string; agendaItemId: string }
  gatherings: SelectOption[]
  // Les points d'ordre du jour du rassemblement choisi.
  agendaItems: SelectOption[]
  editor: EditorUrls
  // Pas encore de fiche pour une nouvelle décision.
  urls: { cycles: string; index: string; show: string | null; submit: string }
}

const LABELS = { title: 'La décision', summary: 'En une phrase', takenAt: 'Prise le', gatheringId: 'Prise pendant', agendaItemId: 'Point d’ordre du jour', base: 'La décision' }

export function DecisionForm({ decision, gatherings, agendaItems, editor, urls }: DecisionFormProps) {
  const { bodyHtml, ...fields } = decision
  const form = useForm({ ...fields, body: bodyHtml })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const heading = urls.show ? 'Modifier la décision' : 'Consigner une décision'

  const set = (change: Partial<typeof data>) => {
    form.setData((current) => ({ ...current, ...change }))
    form.clearErrors(...(Object.keys(change) as (keyof typeof data)[]))
  }

  // Un autre rassemblement : Rails envoie ses points, la saisie reste. `only`
  // attend le nom de la prop côté Rails.
  const chooseGathering = (gatheringId: string) => {
    set({ gatheringId, agendaItemId: '' })
    router.reload({ only: ['agenda_items'], data: { gathering_id: gatheringId, agenda_item_id: undefined } })
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const missing: Record<string, string> = {}
    if (!data.title.trim()) missing.title = 'Donne un titre à la décision.'
    if (!data.summary.trim()) missing.summary = 'Résume-la en une phrase.'
    if (!data.takenAt) missing.takenAt = 'Donne sa date.'
    form.clearErrors()
    if (Object.keys(missing).length > 0) return form.setError(missing as never)
    form.transform((all) => ({
      full_form: true,
      decision: { title: all.title, summary: all.summary, taken_at: all.takenAt, body: all.body, gathering_id: all.gatheringId, agenda_item_id: all.agendaItemId },
    }))
    form.submit(urls.show ? 'patch' : 'post', urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title={heading} />
      <PageHeader
        crumbs={[
          { label: 'Cycles', href: urls.cycles },
          { label: 'Registre des décisions', href: urls.index },
          ...(urls.show ? [{ label: decision.title, href: urls.show }] : []),
          { label: heading },
        ]}
        title={heading}
      />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <TextField label={LABELS.title} hint="Court et reconnaissable : « Remplacer la chaudière »." autoComplete="off" value={data.title} error={errors.title} onChange={(event) => set({ title: event.target.value })} />
        <TextField label={LABELS.summary} hint="Ce qu’on lit quand on est pressé." autoComplete="off" value={data.summary} error={errors.summary} onChange={(event) => set({ summary: event.target.value })} />
        <DateField label={LABELS.takenAt} value={data.takenAt} error={errors.takenAt} onChange={(event) => set({ takenAt: event.target.value })} />
        <SearchableSelect label={LABELS.gatheringId} placeholder="Chercher un rassemblement…" hint="Facultatif." clearable options={gatherings} value={data.gatheringId} onChange={chooseGathering} />
        {data.gatheringId && agendaItems.length > 0 && (
          <SearchableSelect label={LABELS.agendaItemId} placeholder="Chercher un point…" hint="Facultatif." clearable options={agendaItems} value={data.agendaItemId} onChange={(agendaItemId) => set({ agendaItemId })} />
        )}
        <div className="ui-field">
          <span className="ui-label">Le détail</span>
          <RichTextEditor label="Le détail" initialHtml={bodyHtml} onChange={(html) => form.setData('body', html)} {...editor} />
        </div>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {urls.show ? 'Enregistrer' : 'Consigner la décision'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.show ?? urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
