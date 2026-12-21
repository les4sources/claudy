import { useEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'

import { Icon } from './Icon'
import { useTopDialog } from './overlay'

// Le petit message en bas de l'écran après un geste réversible (« Action
// archivée ») avec « Annuler ». Il part seul après `duration` ms ; il reste
// tant que la souris ou le focus est dessus. Pour un message qui doit rester lu, c'est
// `Flash` en tête de page. Une fenêtre ouverte ? Il se pose dedans : derrière
// elle, on ne le verrait pas et « Annuler » ne répondrait pas.
// Remplace le contrôleur Stimulus `undo-toast`.
export function Toast({
  message,
  onUndo,
  onClose,
  duration = 6000,
}: {
  message: string | null
  onUndo?: () => void
  onClose: () => void
  duration?: number
}) {
  const dialog = useTopDialog(Boolean(message))
  const close = useRef(onClose)
  close.current = onClose
  const [held, setHeld] = useState(false)
  useEffect(() => {
    if (!message || duration <= 0 || held) return
    const timer = window.setTimeout(() => close.current(), duration)
    return () => window.clearTimeout(timer)
  }, [message, duration, held])
  useEffect(() => setHeld(false), [message])

  if (!message) return null
  return createPortal(
    <div
      className="ui-toast"
      role="status"
      aria-live="polite"
      onMouseEnter={() => setHeld(true)}
      onMouseLeave={() => setHeld(false)}
      onFocus={() => setHeld(true)}
      onBlur={() => setHeld(false)}
    >
      <span className="ui-toast-m">{message}</span>
      {onUndo && (
        <button
          type="button"
          className="ui-toast-u"
          onClick={() => {
            onUndo()
            onClose()
          }}
        >
          <Icon name="undo" size={16} />
          Annuler
        </button>
      )}
      <button type="button" className="ui-toast-x" aria-label="Fermer" onClick={onClose}>
        <Icon name="x" size={16} />
      </button>
    </div>,
    dialog ?? document.body,
  )
}
