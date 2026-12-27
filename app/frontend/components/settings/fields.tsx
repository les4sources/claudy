// Les champs qui reviennent d'une fiche de Paramètres à l'autre : une photo avec
// son aperçu, une présentation en texte riche, un montant.
import { useMemo } from 'react'

import { isUnreadable, toCents, UNREADABLE_AMOUNT } from '../../utils/money'
import { FileField, RichTextEditor, type EditorUrls } from '../ui'

export function PhotoField({
  current,
  file,
  error,
  onFile,
  label = 'Photo',
  hint = 'JPG, PNG ou GIF.',
  accept = 'image/jpeg,image/png,image/gif',
}: {
  current: string | null
  file: File | null
  error?: string
  onFile: (file: File | null) => void
  label?: string
  hint?: string
  accept?: string
}) {
  const preview = useMemo(() => (file ? URL.createObjectURL(file) : current), [file, current])
  return (
    <div className="ui-xp-photof">
      {preview && <img src={preview} alt="Aperçu de l’image" />}
      <FileField label={label} hint={hint} accept={accept} error={error} onFiles={([picked]) => onFile(picked ?? null)} />
    </div>
  )
}

export function DescriptionField({ label, html, editor, onChange }: { label: string; html: string; editor: EditorUrls; onChange: (html: string) => void }) {
  return (
    <div className="ui-field">
      <span className="ui-label">{label}</span>
      <RichTextEditor label={label} initialHtml={html} onChange={onChange} {...editor} />
    </div>
  )
}

// Un montant tapé, tel que Rails l'attend (« 12,50 » → « 12.50 ») ; vide reste vide.
export function priceParam(text: string): string {
  const cents = toCents(text)
  return cents === null ? '' : (cents / 100).toFixed(2)
}

export function priceError(text: string, { required = false } = {}): string | undefined {
  if (required && !text.trim()) return 'Écris un montant, 0 si c’est gratuit.'
  return isUnreadable(text) ? UNREADABLE_AMOUNT : undefined
}
