import { Icon } from '../ui'
import { keyOf, useDesk } from './Desk'
import type { Item } from './types'

// La case posée SUR le pictogramme : elle apparaît au survol, ou dès qu'une
// sélection est commencée.
export function PickBox({ item }: { item: Item }) {
  const { selected, toggle } = useDesk()
  return (
    <label className="ui-check ui-docs-check">
      <input
        type="checkbox"
        className="ui-check-i"
        checked={selected.has(keyOf(item))}
        aria-label={item.kind === 'folder' ? `Choisir le dossier ${item.name}` : `Choisir ${item.name}`}
        onChange={(event) => toggle([item], event.target.checked)}
      />
      <span className="ui-check-b" aria-hidden="true">
        <Icon name="check" size={14} />
      </span>
    </label>
  )
}

// Ce qu'un élément montre de son état : coché, ou en train d'être glissé.
export function useItemState(item: Item): string {
  const { selected, dragging } = useDesk()
  return `${selected.has(keyOf(item)) ? ' is-selected' : ''}${dragging?.some((other) => keyOf(other) === keyOf(item)) ? ' is-dragging' : ''}`
}
