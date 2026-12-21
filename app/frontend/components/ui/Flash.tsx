import { usePage } from '@inertiajs/react'
import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'

import { Icon } from './Icon'
import { STATUS_SHAPES } from './glyphs'
import { useTopDialog } from './overlay'

const STICKY_MS = 6000

// Les messages « C'est enregistré » / « Ça n'a pas marché » des écrans React.
// Rails les pose comme partout (`redirect_to …, notice:` / `alert:`) ; Inertia
// les passe dans `page.flash`, au premier chargement comme après une visite.
// La mise en page ne rend PAS `layouts/components/messages` sur un écran
// React : c'est ce composant, posé par `PageFrame` sur toutes les pages.
//
// Un geste en bas de page ne remonte pas en haut : le message reste donc collé
// en haut de l'ÉCRAN. Un « c'est fait » reprend sa place en tête de page après
// quelques secondes ; un refus reste sous les yeux jusqu'à ce qu'on le ferme.
// Une fenêtre est ouverte ? Il se pose dedans, sinon elle le cacherait.
export function Flash() {
  const { flash } = usePage()
  const messages = [
    ...(flash?.notice ? [{ kind: 'ok' as const, text: flash.notice }] : []),
    ...(flash?.info ? [{ kind: 'todo' as const, text: flash.info }] : []),
    ...(flash?.alert ? [{ kind: 'no' as const, text: flash.alert }] : []),
  ]
  const signature = messages.map((m) => m.text).join('|')
  const [hidden, setHidden] = useState('')
  const [stuck, setStuck] = useState(true)
  const refused = Boolean(flash?.alert)

  // Un nouveau message réapparaît même s'il a le même texte qu'un message fermé
  // plus tôt : la fermeture vaut pour ce message-là seulement.
  useEffect(() => {
    setHidden('')
    setStuck(true)
    if (refused) return
    const timer = window.setTimeout(() => setStuck(false), STICKY_MS)
    return () => window.clearTimeout(timer)
  }, [flash, refused])

  const shown = messages.length > 0 && hidden !== signature
  const top = useTopDialog(shown)
  // Un « c'est fait » ne reste pas devant une fenêtre : il l'a dit, il s'efface.
  const dialog = stuck || refused ? top : null
  if (!shown) return null
  const list = (
    <div className={`ui-flash-list${dialog ? ' is-over' : stuck ? ' is-stuck' : ''}`}>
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
  return dialog ? createPortal(list, dialog) : list
}
