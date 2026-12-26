import type { ReactNode } from 'react'

import { Icon } from './Icon'

// La barre de SÉLECTION : on coche des lignes (ou des bandes de l'agenda), elle
// monte du bas de l'écran avec ce qui est choisi et ce qu'on peut en faire. Rien
// de choisi : pas de barre, sauf si `hint` dit quoi choisir. Les gestes sont des
// `Button` ; un geste impossible reste là, désactivé.
export function SelectionBar({
  items,
  onRemove,
  onClear,
  clearLabel = 'Tout décocher',
  hint,
  children,
}: {
  items: { id: number | string; label: string }[]
  onRemove: (id: number | string) => void
  onClear: () => void
  clearLabel?: string
  hint?: string
  children?: ReactNode
}) {
  if (items.length === 0 && !hint) return null
  return (
    <div className="ui-selbar" role="region" aria-label="Sélection">
      <p className="ui-sr" role="status">
        {items.length} choisi{items.length > 1 ? 's' : ''}
      </p>
      {items.length === 0 ? (
        <p className="ui-selbar-hint">{hint}</p>
      ) : (
        <ul className="ui-selbar-l">
          {items.map((item) => (
            <li key={item.id}>
              <button type="button" className="ui-afilter" onClick={() => onRemove(item.id)} aria-label={`Retirer ${item.label}`}>
                {item.label}
                <Icon name="x" size={14} />
              </button>
            </li>
          ))}
        </ul>
      )}
      <div className="ui-selbar-a">
        {children}
        <button type="button" className="ui-card-link" onClick={onClear}>
          {clearLabel}
        </button>
      </div>
    </div>
  )
}
