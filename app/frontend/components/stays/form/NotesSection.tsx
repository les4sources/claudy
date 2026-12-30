// Les deux notes d'un séjour, une à la fois. L'onglet dit si la note contient
// quelque chose, sans avoir à l'ouvrir (Michael, 2026-12-30).
import { useId, useState, type KeyboardEvent } from 'react'

import { RichTextEditor, type EditorUrls } from '../../ui'
import { Block } from './Block'
import { hasText } from './model'
import type { Values } from './types'

const NOTES = [
  { field: 'internalNotes', tab: 'Interne', label: 'Note interne', hint: 'Pour l’équipe, jamais visible du client.' },
  { field: 'publicNotes', tab: 'Client', label: 'Note pour le client', hint: 'Le client la lit sur la page de son séjour.' },
] as const

export function NotesSection({ first, values, set, editor }: { first: Values; values: Values; set: (change: Partial<Values>) => void; editor: EditorUrls }) {
  const id = useId()
  const [open, setOpen] = useState(0)
  const onKeyDown = (event: KeyboardEvent<HTMLDivElement>) => {
    if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return
    event.preventDefault()
    const next = 1 - open
    setOpen(next)
    document.getElementById(`${id}-tab-${next}`)?.focus()
  }
  return (
    <Block title="Notes">
      <div className="ui-sf-tabs" role="tablist" aria-label="Notes" onKeyDown={onKeyDown}>
        {NOTES.map(({ field, tab }, index) => {
          const filled = hasText(values[field])
          return (
            <button key={field} id={`${id}-tab-${index}`} type="button" role="tab" aria-selected={open === index} aria-controls={`${id}-${index}`} tabIndex={open === index ? 0 : -1} onClick={() => setOpen(index)}>
              {tab}
              <span className={filled ? 'is-filled' : undefined}>{filled ? 'Remplie' : 'Vide'}</span>
            </button>
          )
        })}
      </div>
      {/* Les deux éditeurs restent montés : passer de l'un à l'autre ne perd rien. */}
      {NOTES.map(({ field, label, hint }, index) => (
        <div key={field} id={`${id}-${index}`} className="ui-field" role="tabpanel" aria-labelledby={`${id}-tab-${index}`} hidden={open !== index}>
          <RichTextEditor label={label} initialHtml={first[field]} rows="6rem" simple onChange={(html) => set({ [field]: html } as Partial<Values>)} {...editor} />
          <p className="ui-hint">{hint}</p>
        </div>
      ))}
    </Block>
  )
}
