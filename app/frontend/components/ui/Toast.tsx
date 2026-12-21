import { useEffect } from 'react'

import { Icon } from './Icon'

// Le petit message en bas de l'écran après un geste réversible (« Action
// archivée ») avec « Annuler ». Il part seul après `duration` ms ; il reste
// tant que la souris est dessus. Pour un message qui doit rester lu, c'est
// `Flash` en tête de page.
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
  useEffect(() => {
    if (!message || duration <= 0) return
    const timer = window.setTimeout(onClose, duration)
    return () => window.clearTimeout(timer)
  }, [message, duration, onClose])

  if (!message) return null
  return (
    <div className="ui-toast" role="status" aria-live="polite">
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
    </div>
  )
}
