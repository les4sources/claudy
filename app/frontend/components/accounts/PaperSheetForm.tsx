import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, ChoiceField, DateField, FileField, FormActions, FormErrors, FormSection, TextArea, UnsavedGuard, type SelectOption } from '../ui'
import { SheetPhoto, type Photo } from './SheetPhoto'

export type PaperSheetFormProps = {
  sheet: { periodMonth: string; channel: string; entryMode: string; notes: string }
  photo: Photo | null
  channels: SelectOption[]
  entryModes: SelectOption[]
  urls: { index: string; encode: string | null; update: string | null }
}

const LABELS = { periodMonth: 'Mois', channel: 'Canal', entryMode: 'Mode de saisie', photo: 'Photo de la fiche', notes: 'Notes' }

// Une fiche par mois et par canal. On l'encode ensuite dans la grille.
export function PaperSheetForm({ sheet, photo, channels, entryModes, urls }: PaperSheetFormProps) {
  const form = useForm({ ...sheet, photo: null as File | null })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      paper_sheet: {
        period_month: all.periodMonth,
        channel: all.channel,
        entry_mode: all.entryMode,
        notes: all.notes,
        // Sans nouveau fichier, la photo en place ne bouge pas.
        ...(all.photo && { photo: all.photo }),
      },
    }))
    if (urls.update) form.patch(urls.update, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="La fiche">
          <DateField
            label={LABELS.periodMonth}
            required
            value={data.periodMonth}
            error={errors.periodMonth}
            hint="N’importe quel jour du mois : la fiche se cale sur le premier."
            onChange={(event) => form.setData('periodMonth', event.target.value)}
          />
          <ChoiceField label={LABELS.channel} options={channels} value={data.channel} error={errors.channel} onChange={(channel) => form.setData('channel', channel)} />
          <ChoiceField label={LABELS.entryMode} options={entryModes} value={data.entryMode} error={errors.entryMode} onChange={(mode) => form.setData('entryMode', mode)} />
        </FormSection>
        <FormSection title="La pièce" hint="La fiche papier reste le justificatif : sa photo permet de retrouver l’origine d’une ligne contestée.">
          <FileField
            label={LABELS.photo}
            accept="image/*,application/pdf"
            error={errors.photo}
            hint={photo ? 'Un nouveau fichier remplace celui-ci.' : undefined}
            onFiles={(files) => form.setData('photo', files[0] ?? null)}
          />
          {photo && <SheetPhoto photo={photo} />}
          <TextArea label={LABELS.notes} rows={3} value={data.notes} error={errors.notes} onChange={(event) => form.setData('notes', event.target.value)} />
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {urls.update ? 'Enregistrer' : 'Créer la fiche'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.encode ?? urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
