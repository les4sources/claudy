// Écrire un chapitre du Guide : son titre, sa section, son texte (Markdown,
// `MarkdownEditor`), et ce qui change, pour l'historique.
import { Head, Link, useForm } from '@inertiajs/react'
import { DirectUpload } from '@rails/activestorage'
import { lazy, Suspense, type FormEvent } from 'react'

import { ActionButton, Button, FormActions, FormErrors, PageHeader, SearchableSelect, TextField, UnsavedGuard, type SelectOption } from '../ui'
import type { Linkable } from './MarkdownEditor'

// Tiptap pèse lourd et ne sert qu'ici : les autres écrans ne le téléchargent pas.
const MarkdownEditor = lazy(() => import('./MarkdownEditor').then((module) => ({ default: module.MarkdownEditor })))

// Les images du Guide partent tout de suite chez Active Storage ;
// à l'enregistrement, `Guide::SavePage` les rattache au chapitre.
function directUpload(image: File, url: string): Promise<string> {
  return new Promise((resolve, reject) =>
    new DirectUpload(image, url).create((error, blob) =>
      error ? reject(new Error()) : resolve(`/rails/active_storage/blobs/redirect/${blob.signed_id}/${encodeURIComponent(blob.filename)}`),
    ),
  )
}

export type ChapterFormProps = {
  chapter: { title: string; guideChapterId: string; body: string }
  sections: SelectOption[]
  linkable: Linkable[]
  persisted: boolean
  urls: { root: string; section: string; back: string; submit: string; upload: string }
}

const LABELS = { title: 'Titre', guideChapterId: 'Section', body: 'Contenu', summary: 'Ce qui change', chapter: 'Section', base: 'Le chapitre' }

export function ChapterForm({ chapter, sections, linkable, persisted, urls }: ChapterFormProps) {
  const form = useForm({ ...chapter, summary: '' })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const heading = persisted ? 'Modifier le chapitre' : 'Nouveau chapitre'
  const home = sections.find(({ value }) => String(value) === chapter.guideChapterId)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.clearErrors()
    if (!data.title.trim()) return form.setError('title', 'Donne un titre au chapitre.')
    form.transform((all) => ({ guide_page: { title: all.title, guide_chapter_id: all.guideChapterId, body: all.body, summary: all.summary } }))
    form.submit(persisted ? 'patch' : 'post', urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title={heading} />
      <PageHeader
        crumbs={[
          { label: 'Le Guide des 4 Sources', href: urls.root },
          ...(home ? [{ label: home.label, href: urls.section }] : []),
          ...(persisted ? [{ label: chapter.title, href: urls.back }] : []),
          { label: heading },
        ]}
        title={heading}
        actions={
          persisted && (
            <ActionButton
              variant="ghost"
              icon="trash"
              href={urls.submit}
              method="delete"
              confirm={{ title: `Retirer « ${chapter.title} » du Guide ?`, text: 'Son historique est conservé.', confirmLabel: 'Retirer le chapitre', danger: true }}
            >
              Retirer du Guide
            </ActionButton>
          )
        }
      />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form ui-wr-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <div className="ui-gd-form-top">
          <TextField
            label={LABELS.title}
            placeholder="Soumettre une note de frais"
            autoComplete="off"
            maxLength={160}
            value={data.title}
            error={errors.title}
            onChange={(event) => (form.setData('title', event.target.value), form.clearErrors('title'))}
          />
          <SearchableSelect
            label={LABELS.guideChapterId}
            placeholder="Chercher une section…"
            options={sections}
            value={data.guideChapterId}
            error={errors.chapter}
            onChange={(guideChapterId) => form.setData('guideChapterId', guideChapterId)}
          />
        </div>
        <Suspense fallback={<div className="ui-wr ui-wr-wait" aria-busy="true" aria-label="L’éditeur arrive…" />}>
          <MarkdownEditor label={LABELS.body} initial={chapter.body} onChange={(body) => form.setData('body', body)} linkable={linkable} uploadImage={(image) => directUpload(image, urls.upload)} />
        </Suspense>
        <TextField
          label={LABELS.summary}
          hint="Facultatif : inscrit dans l’historique du chapitre, à côté de ton nom."
          placeholder="Ajout du bac « Admin » pour les tickets"
          autoComplete="off"
          maxLength={250}
          value={data.summary}
          onChange={(event) => form.setData('summary', event.target.value)}
        />
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {persisted ? 'Enregistrer' : 'Publier le chapitre'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.back}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
