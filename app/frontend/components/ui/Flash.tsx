import type { PendingVisit } from '@inertiajs/core'
import { router, usePage } from '@inertiajs/react'
import { useCallback, useEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'

import { Button } from './Button'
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
//
// La connexion coupe pendant un envoi ou un changement de page : Rails n'a rien
// répondu, c'est donc l'écran qui le dit ici (voir `useLostConnection`).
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
  const [lost, forgetLost] = useLostConnection()

  // Un nouveau message réapparaît même s'il a le même texte qu'un message fermé
  // plus tôt : la fermeture vaut pour ce message-là seulement.
  useEffect(() => {
    setHidden('')
    setStuck(true)
    if (refused) return
    const timer = window.setTimeout(() => setStuck(false), STICKY_MS)
    return () => window.clearTimeout(timer)
  }, [flash, refused])

  // Un « c'est fait » d'avant la coupure n'a rien à faire à côté d'elle.
  useEffect(() => {
    if (lost) setHidden(signature)
  }, [lost, signature])

  const told = messages.length > 0 && hidden !== signature
  const shown = told || lost !== null
  const top = useTopDialog(shown)
  // Un « c'est fait » ne reste pas devant une fenêtre : il l'a dit, il s'efface.
  const dialog = stuck || refused || lost ? top : null
  if (!shown) return null
  const list = (
    <div className={`ui-flash-list${dialog ? ' is-over' : stuck || lost ? ' is-stuck' : ''}`}>
      {lost && (
        <div className="ui-flash ui-flash-no" role="alert">
          <svg className="ui-flash-ico" viewBox="0 0 12 12" aria-hidden="true" dangerouslySetInnerHTML={{ __html: STATUS_SHAPES.no }} />
          <p>
            {lost.method === 'get'
              ? 'La connexion a coupé : la page n’a pas pu se charger.'
              : 'La connexion a coupé : rien ne confirme que c’est enregistré. Vérifie ta connexion, puis recommence.'}
          </p>
          {lost.method === 'get' && (
            <Button small onClick={() => retry(lost)}>
              Réessayer
            </Button>
          )}
          <button type="button" className="ui-ibtn" aria-label="Fermer le message" onClick={forgetLost}>
            <Icon name="x" size={16} />
          </button>
        </div>
      )}
      {told && messages.map((message) => (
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

// La visite que la connexion a fait échouer, jusqu'à la suivante ou la croix.
//
// Seule une LECTURE se relance d'ici : un envoi coupé a pu arriver jusqu'à
// Rails sans que la réponse revienne, le renvoyer tout seul ferait des
// doublons. La personne vérifie, et son bouton est toujours là.
// Un chargement de fond (préchargement, sondage) échoue sans bruit. Un écran qui
// s'en occupe lui-même rend `false` depuis `onNetworkError`.
function useLostConnection(): [PendingVisit | null, () => void] {
  const [lost, setLost] = useState<PendingVisit | null>(null)
  const running = useRef<PendingVisit[]>([])
  useEffect(() => {
    const offs = [
      router.on('start', ({ detail: { visit } }) => {
        running.current.push(visit)
        if (!inBackground(visit)) setLost(null)
      }),
      router.on('finish', ({ detail: { visit } }) => {
        const rank = running.current.findIndex((other) => other.method === visit.method && address(other) === address(visit))
        if (rank >= 0) running.current.splice(rank, 1)
      }),
      router.on('networkError', ({ detail: { error } }) => {
        const url = (error as { url?: string }).url
        const visit = [...running.current].reverse().find((other) => address(other) === url) ?? running.current.at(-1)
        if (visit && !inBackground(visit)) setLost(visit)
        // C'est dit à l'écran : pas d'erreur de plus en console.
        return false
      }),
    ]
    return () => offs.forEach((off) => off())
  }, [])
  return [lost, useCallback(() => setLost(null), [])]
}

const address = (visit: PendingVisit) => visit.url.href.split('#')[0]
const inBackground = (visit: PendingVisit) => visit.prefetch || (visit.method === 'get' && visit.async && !visit.showProgress)
const retry = ({ url, preserveScroll, preserveState, replace, only, except }: PendingVisit) =>
  router.visit(url, { preserveScroll, preserveState, replace, only, except })
