import { useEffect, useState } from 'react'

import { Icon } from './Icon'

// La case RONDE d'une chose à faire : cocher l'enregistre tout de suite.
// `onToggle` rend la promesse de la visite ; la case se coche sans attendre, et
// revient en arrière si Rails refuse. Pour un choix dans un formulaire, c'est
// `CheckboxField`. `large` : devant un titre de page.
export function Check({ checked, onToggle, label, large = false }: { checked: boolean; onToggle: (checked: boolean) => Promise<unknown>; label: string; large?: boolean }) {
  const [shown, setShown] = useState(checked)
  const [busy, setBusy] = useState(false)
  useEffect(() => setShown(checked), [checked])

  const toggle = async () => {
    if (busy) return
    setBusy(true)
    setShown(!shown)
    try {
      await onToggle(!shown)
    } catch {
      setShown(shown)
    } finally {
      setBusy(false)
    }
  }

  return (
    <label className={`ui-check${large ? ' ui-check-l' : ''}`}>
      <input type="checkbox" className="ui-check-i" checked={shown} aria-label={label} aria-busy={busy || undefined} onChange={() => void toggle()} />
      <span className="ui-check-b" aria-hidden="true">
        <Icon name="check" size={large ? 18 : 14} />
      </span>
    </label>
  )
}
