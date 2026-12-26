// Une section du Guide : son titre, son introduction, et qui la lit.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { ActionButton, Button, FormActions, FormErrors, MultiChoiceField, PageHeader, TextField, UnsavedGuard, type SelectOption } from '../ui'

export type SectionFormProps = {
  section: { title: string; description: string; accessRoles: string[] }
  roles: SelectOption[]
  persisted: boolean
  // Vide : ni chapitre ni tableau.
  removable: boolean
  urls: { root: string; back: string; submit: string }
}

const LABELS = { title: 'Titre', description: 'Introduction', accessRoles: 'Qui lit cette section', base: 'La section' }

export function SectionForm({ section, roles, persisted, removable, urls }: SectionFormProps) {
  const form = useForm(section)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const heading = persisted ? 'Modifier la section' : 'Nouvelle section'

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.clearErrors()
    if (!data.title.trim()) return form.setError('title', 'Donne un titre à la section.')
    form.transform((all) => ({ guide_chapter: { title: all.title, description: all.description, access_roles: all.accessRoles } }))
    form.submit(persisted ? 'patch' : 'post', urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title={heading} />
      <PageHeader
        crumbs={[{ label: 'Le Guide des 4 Sources', href: urls.root }, ...(persisted ? [{ label: section.title, href: urls.back }] : []), { label: heading }]}
        title={heading}
        actions={
          removable && (
            <ActionButton
              variant="ghost"
              icon="trash"
              href={urls.submit}
              method="delete"
              confirm={{ title: `Supprimer la section « ${section.title} » ?`, text: 'Elle est vide : aucun chapitre ne se perd.', confirmLabel: 'Supprimer la section', danger: true }}
            >
              Supprimer
            </ActionButton>
          )
        }
      />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <TextField
          label={LABELS.title}
          placeholder="Procédures"
          autoComplete="off"
          maxLength={120}
          value={data.title}
          error={errors.title}
          onChange={(event) => (form.setData('title', event.target.value), form.clearErrors('title'))}
        />
        <TextField
          label={LABELS.description}
          hint="Facultatif : une phrase sous le titre, comme « Les gestes administratifs du quotidien, pas à pas »."
          autoComplete="off"
          value={data.description}
          error={errors.description}
          onChange={(event) => form.setData('description', event.target.value)}
        />
        <MultiChoiceField
          label={LABELS.accessRoles}
          hint="Les Sourciers lisent toutes les sections. Porteur·euse : les comptes restreints à leurs activités, et ceux qui ont ce rôle."
          options={roles}
          values={data.accessRoles}
          onChange={(accessRoles) => form.setData('accessRoles', accessRoles)}
        />
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {persisted ? 'Enregistrer' : 'Créer la section'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.back}>
            Annuler
          </Link>
        </FormActions>
        {persisted && !removable && <p className="ui-hint">Pour supprimer cette section, déplace ou retire d’abord ses chapitres et ses tableaux.</p>}
      </form>
    </>
  )
}
