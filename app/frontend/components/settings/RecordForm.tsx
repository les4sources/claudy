// Le formulaire d'une fiche de Paramètres (un rôle, un espace, un produit…) :
// l'en-tête avec « Supprimer », les erreurs, la garde contre la perte d'une
// saisie, les deux boutons du pied. L'écran n'écrit que ses champs.
import type { RequestPayload } from '@inertiajs/core'
import { Head, Link } from '@inertiajs/react'
import type { ReactNode } from 'react'

import { ActionButton, Button, FormActions, FormErrors, PageHeader, UnsavedGuard, type Crumb } from '../ui'
import { useRecordForm, type FieldsOf } from './useRecordForm'

// `back` : où mène « Annuler », quand ce n'est pas la liste.
export type RecordShell = { persisted: boolean; urls: { index: string; submit: string; back?: string } }

export function RecordForm<T extends Record<string, any>>({
  section,
  trail = [],
  title,
  phrase,
  initial,
  labels,
  check,
  payload,
  persisted,
  urls,
  submitLabel,
  remove,
  children,
}: RecordShell & {
  // La section, dans le fil d'Ariane, vers la liste.
  section: string
  // Ce qui la précède dans le fil d'Ariane.
  trail?: Crumb[]
  title: string
  phrase?: ReactNode
  initial: T
  labels: Record<string, string>
  check?: (data: T) => Record<string, string | undefined>
  payload: (data: T) => RequestPayload
  submitLabel: string
  remove?: { title: string; text?: ReactNode; confirmLabel: string }
  children: (fields: FieldsOf<T>) => ReactNode
}) {
  const { data, errors, set, bind, onSubmit, dirty, processing } = useRecordForm({ initial, check, payload, method: persisted ? 'patch' : 'post', url: urls.submit })

  return (
    <>
      <Head title={title} />
      <PageHeader
        crumbs={[...trail, { label: section, href: urls.index }, { label: title }]}
        title={title}
        phrase={phrase}
        actions={
          persisted &&
          remove && (
            <ActionButton variant="ghost" icon="trash" href={urls.submit} method="delete" confirm={{ ...remove, danger: true }}>
              Supprimer
            </ActionButton>
          )
        }
      />
      <UnsavedGuard dirty={dirty} />
      <form className="ui-form" onSubmit={onSubmit} noValidate>
        <FormErrors errors={errors} labels={labels} />
        {children({ data, errors, set, bind })}
        <FormActions>
          <Button type="submit" variant="primary" loading={processing}>
            {persisted ? 'Enregistrer' : submitLabel}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.back ?? urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
