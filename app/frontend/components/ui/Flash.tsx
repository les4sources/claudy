import { usePage } from '@inertiajs/react'
import { useEffect, useState } from 'react'

import { Icon } from './Icon'
import { STATUS_SHAPES } from './glyphs'

// Les messages « C'est enregistré » / « Ça n'a pas marché » des écrans React.
// Rails les pose comme partout (`redirect_to …, notice:` / `alert:`) ; Inertia
// les passe dans `page.flash`, au premier chargement comme après une visite.
// La mise en page ne rend PAS `layouts/components/messages` sur un écran
// React : c'est ce composant, posé par `PageFrame` sur toutes les pages.
export function Flash() {
  const { flash } = usePage()
  const messages = [
    ...(flash?.notice ? [{ kind: 'ok' as const, text: flash.notice }] : []),
    ...(flash?.info ? [{ kind: 'todo' as const, text: flash.info }] : []),
    ...(flash?.alert ? [{ kind: 'no' as const, text: flash.alert }] : []),
  ]
  const signature = messages.map((m) => m.text).join('|')
  const [hidden, setHidden] = useState('')

  // Un nouveau message réapparaît même s'il a le même texte qu'un message fermé
  // plus tôt : la fermeture vaut pour ce message-là seulement.
  useEffect(() => setHidden(''), [flash])

  if (messages.length === 0 || hidden === signature) return null
  return (
    <div className="ui-flash-list">
      {messages.map((message) => (
        <div key={message.kind} className={`ui-flash ui-flash-${message.kind}`} role={message.kind === 'no' ? 'alert' : 'status'}>
          <svg className="ui-flash-ico" viewBox="0 0 12 12" aria-hidden="true" dangerouslySetInnerHTML={{ __html: STATUS_SHAPES[message.kind] }} />
          <p>{message.text}</p>
          <button type="button" className="ui-ibtn" aria-label="Fermer le message" onClick={() => setHidden(signature)}>
            <Icon name="x" size={16} />
          </button>
        </div>
      ))}
    </div>
  )
}
