// Le menu d'une colonne (clic sur son titre) : nom, type, insérer, déplacer,
// figer, trier, supprimer. La maquette validée par Michael le 2026-12-17.
import { useRef, useState, type RefObject } from 'react'

import { Popover } from '../ui'
import { COLUMN_TYPES, PIN_ICON } from './columns'
import { Glyph } from './Glyph'
import type { Column, ColumnType } from './types'

export type ColumnAction =
  | { kind: 'rename'; name: string }
  | { kind: 'type'; type: ColumnType }
  | { kind: 'insert'; side: 'left' | 'right' }
  | { kind: 'move'; side: 'left' | 'right' }
  | { kind: 'freeze' }
  | { kind: 'unfreeze' }
  | { kind: 'sort'; dir: 'asc' | 'desc' }
  | { kind: 'delete' }

export function ColumnMenu({
  anchor,
  column,
  index,
  count,
  frozen,
  filled,
  onAction,
  onClose,
}: {
  anchor: RefObject<HTMLElement | null>
  column: Column
  index: number
  count: number
  frozen: number
  filled: number
  onAction: (action: ColumnAction) => void
  onClose: () => void
}) {
  const [name, setName] = useState(column.name)
  const [confirming, setConfirming] = useState(false)
  const committed = useRef(false)
  const commitName = () => {
    const clean = name.trim()
    if (!committed.current && clean && clean !== column.name) {
      committed.current = true
      onAction({ kind: 'rename', name: clean })
    }
  }
  const act = (action: ColumnAction) => {
    commitName()
    onAction(action)
    onClose()
  }
  const isFrozen = index < frozen

  return (
    <Popover anchor={anchor} onClose={() => (commitName(), onClose())} width={340} label={`Colonne ${column.name}`}>
      <div className="gt-lbl">Nom de la colonne</div>
      <div className="gt-pop-in">
        <input
          className="ui-input gt-inp-s"
          value={name}
          autoFocus
          aria-label="Nom de la colonne"
          onChange={(event) => setName(event.target.value)}
          onBlur={commitName}
          onKeyDown={(event) => {
            if (event.key === 'Enter') {
              event.preventDefault()
              commitName()
              onClose()
            }
          }}
        />
      </div>
      <div className="gt-lbl">Type</div>
      <div className="gt-types">
        {COLUMN_TYPES.map((type) => (
          <button
            key={type.id}
            type="button"
            className="gt-opt gt-opt-type"
            aria-pressed={column.type === type.id}
            onClick={() => (type.id === column.type ? onClose() : act({ kind: 'type', type: type.id }))}
          >
            <Glyph d={type.icon} />
            {type.label}
          </button>
        ))}
      </div>
      <div className="gt-sep" />
      <button type="button" className="gt-opt" onClick={() => act({ kind: 'insert', side: 'left' })}>
        Insérer une colonne à gauche
      </button>
      <button type="button" className="gt-opt" onClick={() => act({ kind: 'insert', side: 'right' })}>
        Insérer une colonne à droite
      </button>
      {index > 0 && (
        <button type="button" className="gt-opt" onClick={() => act({ kind: 'move', side: 'left' })}>
          Déplacer à gauche
        </button>
      )}
      {index < count - 1 && (
        <button type="button" className="gt-opt" onClick={() => act({ kind: 'move', side: 'right' })}>
          Déplacer à droite
        </button>
      )}
      <button
        type="button"
        className="gt-opt"
        onClick={() => act(isFrozen && index === frozen - 1 ? { kind: 'unfreeze' } : { kind: 'freeze' })}
      >
        <Glyph d={PIN_ICON} />
        {isFrozen && index === frozen - 1 ? 'Ne plus figer les colonnes' : 'Figer jusqu’à cette colonne'}
      </button>
      <button type="button" className="gt-opt" onClick={() => act({ kind: 'sort', dir: 'asc' })}>
        Trier de A à Z
      </button>
      <button type="button" className="gt-opt" onClick={() => act({ kind: 'sort', dir: 'desc' })}>
        Trier de Z à A
      </button>
      <div className="gt-sep" />
      {confirming ? (
        <div className="gt-confirm">
          {filled > 0
            ? `Supprimer « ${column.name} » et ses ${filled} valeur${filled > 1 ? 's' : ''} ?`
            : `Supprimer la colonne « ${column.name} » ?`}
          <div className="gt-confirm-b">
            <button type="button" className="ui-btn ui-btn-s gt-btn-d" onClick={() => act({ kind: 'delete' })}>
              Supprimer
            </button>
            <button type="button" className="ui-btn ui-btn-s" onClick={() => setConfirming(false)}>
              Annuler
            </button>
          </div>
        </div>
      ) : (
        <button type="button" className="gt-opt gt-opt-danger" onClick={() => setConfirming(true)}>
          Supprimer la colonne
        </button>
      )}
    </Popover>
  )
}
