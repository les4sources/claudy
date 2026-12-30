import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from 'react'
import { createPortal } from 'react-dom'

import { Icon } from '../ui'
import type { IconName } from '../ui/glyphs'
import { ALL_EMOJI, EMOJI, emojisOf, type Emoji } from './emoji'
import { fold } from './format'
import { store } from './store'

// Un petit panneau posé contre un bouton, au-dessus de préférence. `along` :
// aligné à gauche du bloc (les propositions de l'éditeur).
export function PopBox({ anchor, along = false, onClose, children }: { anchor: HTMLElement; along?: boolean; onClose: () => void; children: ReactNode }) {
  const box = useRef<HTMLDivElement>(null)
  useLayoutEffect(() => {
    const element = box.current!
    const at = anchor.getBoundingClientRect()
    const { innerWidth, innerHeight } = window
    const { offsetWidth: width, offsetHeight: height } = element
    const x = along ? at.left + 6 : anchor.closest('.mg-cp') ? at.left : at.right - width
    const above = at.top - height - 6
    const y = above < 8 ? Math.min(at.bottom + 6, innerHeight - height - 8) : above
    element.style.left = `${Math.max(8, Math.min(x, innerWidth - width - 8))}px`
    element.style.top = `${Math.max(8, y)}px`
  })
  const close = useRef(onClose)
  close.current = onClose
  useEffect(() => {
    const outside = (event: PointerEvent) => {
      const target = event.target as Node
      if (!box.current?.contains(target) && !anchor.contains(target)) close.current()
    }
    document.addEventListener('pointerdown', outside)
    return () => document.removeEventListener('pointerdown', outside)
  }, [anchor])
  const panel = (
    <div ref={box} className="mg-pop" onMouseDown={along ? (event) => event.preventDefault() : undefined}>
      {children}
    </div>
  )
  // Hors de la fenêtre : elle découpe ce qui dépasse et déplace le repère.
  return along ? createPortal(panel, anchor.closest('.mg')!) : panel
}

export function EmojiPicker({ onPick }: { onPick: (emoji: string) => void }) {
  const [query, setQuery] = useState('')
  const field = useRef<HTMLInputElement>(null)
  useEffect(() => {
    if (!store.phone) field.current?.focus()
  }, [])
  const wanted = fold(query.trim())
  const found = wanted ? ALL_EMOJI.filter(([, words]) => fold(words).includes(wanted)) : []
  const cells = (list: Emoji[]) => (
    <div className="mg-r">
      {list.map(([emoji, words]) => (
        <button key={emoji} type="button" title={words} aria-label={words} onClick={() => onPick(emoji)}>
          {emoji}
        </button>
      ))}
    </div>
  )
  return (
    <div className="mg-emo" role="dialog" aria-label="Choisir un emoji">
      <input
        ref={field}
        className="mg-fld"
        type="search"
        aria-label="Chercher un emoji"
        placeholder="Chercher : pain, coeur, bravo…"
        autoComplete="off"
        value={query}
        onChange={(event) => setQuery(event.target.value)}
        onKeyDown={(event) => {
          if (event.key !== 'Enter' || !found[0]) return
          event.preventDefault()
          onPick(found[0][0])
        }}
      />
      <div className="mg-g">
        {!wanted &&
          Object.keys(EMOJI).map((group) => (
            <section key={group}>
              <h4>{group}</h4>
              {cells(emojisOf(group))}
            </section>
          ))}
        {wanted && (found.length ? cells(found) : <p className="mg-void">Aucun emoji pour « {query} ».</p>)}
      </div>
    </div>
  )
}

// Les autres gestes sur un message : à côté des trois points, ou tous dans la
// feuille du téléphone (`full`).
export function MessageMenu({ id, thread, full = false }: { id: number; thread: boolean; full?: boolean }) {
  const message = store.messages.get(id)
  if (!message) return null
  const mine = message.by === store.me
  const item = (icon: IconName, label: string, act: () => void, danger = false) => (
    <button
      type="button"
      className={`mg-mi${danger ? ' mg-d' : ''}`}
      onClick={() => {
        store.show(null)
        act()
      }}
    >
      <Icon name={icon} size={full ? 21 : 18} />
      {label}
    </button>
  )
  return (
    <>
      {full && !thread && item('thread', 'Répondre dans un fil', () => store.openThread(id))}
      {full && item('bookmark', message.kept ? 'Ne plus garder' : 'Mettre de côté', () => store.keep(id))}
      {message.text && item('copy', 'Copier le texte', () => store.copy(id))}
      {!thread && !mine && item('unread', 'Marquer comme non lu', () => void store.unread(id))}
      {mine && item('pencil', 'Modifier', () => store.startEdit(id))}
      {mine && item('trash', 'Supprimer', () => void store.remove(id), true)}
    </>
  )
}
