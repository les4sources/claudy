// Écrire, corriger ou retirer une note du jour (un post-it de l'agenda). Mêmes
// adresses que toujours (`NotesController`), qui revient à la page.
import { useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { keep } from '../../utils/visits'
import { ActionButton, Button, ChoiceField, Dialog, TextArea } from '../ui'
import type { AgendaProps, Note } from './types'

const FORM = 'agenda-note'

// Ce qu'on ouvre : une note qui existe, ou un jour où en poser une.
export type NoteDraft = Pick<Note, 'body' | 'color' | 'date' | 'dayLabel'> & { url: string | null }

export function NoteDialog({
  note,
  types,
  createUrl,
  onClose,
}: {
  note: NoteDraft
  types: AgendaProps['noteTypes']
  createUrl: string
  onClose: () => void
}) {
  const form = useForm({ body: note.body, color: note.color, date: note.date })
  const errors = form.errors as Record<string, string | undefined>

  const save = (event: FormEvent) => {
    event.preventDefault()
    form.transform((data) => ({ note: data }))
    form.submit(note.url ? 'patch' : 'post', note.url ?? createUrl, { ...keep, onSuccess: onClose })
  }

  return (
    <Dialog
      open
      onClose={onClose}
      over={note.dayLabel}
      title={note.url ? 'Note du jour' : 'Nouvelle note'}
      dirty={form.isDirty}
      footer={
        <>
          <Button small variant="primary" type="submit" form={FORM} loading={form.processing}>
            Enregistrer
          </Button>
          <Button small onClick={onClose}>
            Annuler
          </Button>
          {note.url && (
            <ActionButton
              small
              variant="danger"
              icon="trash"
              href={note.url}
              method="delete"
              onDone={onClose}
              confirm={{ title: 'Supprimer cette note ?', confirmLabel: 'Supprimer', cancelLabel: 'La garder', danger: true }}
            >
              Supprimer
            </ActionButton>
          )}
        </>
      }
    >
      <form id={FORM} onSubmit={save} className="ui-form">
        <TextArea label="Note" rows={4} data-autofocus value={form.data.body} error={errors.body && 'Écris le texte de la note.'} onChange={(event) => form.setData('body', event.target.value)} />
        {/* Tous les types d'un coup, chacun dans sa couleur (Michael, 2026-12-27). */}
        <ChoiceField
          label="Type de note"
          options={types.map((type) => ({ ...type, postit: type.value }))}
          value={form.data.color}
          error={errors.color}
          onChange={(value) => form.setData('color', value)}
        />
      </form>
    </Dialog>
  )
}
