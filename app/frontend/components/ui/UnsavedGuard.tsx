import type { PendingVisit } from '@inertiajs/core'
import { router } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'

import { holdHistory } from '../../utils/history_guard'
import { Confirm } from './Dialog'

const UNSAVED = {
  title: 'Quitter sans enregistrer ?',
  text: 'Tu as des changements non enregistrés ; ils seront perdus.',
  leave: 'Quitter sans enregistrer',
  stay: 'Continuer',
}

// Quitter un FORMULAIRE EN PAGE sans avoir enregistré : on demande d'abord.
// Dans une fenêtre, `Dialog` s'en charge.
//
//   const form = useForm({ … })
//   return <><UnsavedGuard dirty={form.isDirty} /> … </>
//
// Trois portes de sortie : une visite Inertia et les boutons Retour / Suivant
// (la question dans le style de l'app), et le départ complet (lien Slim,
// fermeture, rechargement), où seul le navigateur peut demander. L'envoi du
// formulaire et les gestes de la page passent sans question.
//
// `wording` : ce qu'on perd n'est pas une saisie (un envoi de fichiers en cours).
export function UnsavedGuard({ dirty, wording = UNSAVED }: { dirty: boolean; wording?: { title: string; text: string; leave: string; stay: string } }) {
  const [leave, setLeave] = useState<(() => void) | null>(null)
  const leaving = useRef(false)

  useEffect(() => {
    if (!dirty) return
    const unload = (event: BeforeUnloadEvent) => {
      if (!leaving.current) event.preventDefault()
    }
    window.addEventListener('beforeunload', unload)

    const offVisit = router.on('before', (event) => {
      const visit = event.detail.visit
      if (leaving.current || visit.prefetch || visit.method !== 'get' || visit.url.pathname === window.location.pathname) return
      setLeave(() => () => visitAgain(visit))
      return false
    })
    // Connexion coupée en partant : on est toujours là, la question se repose.
    const offFailure = router.on('networkError', () => {
      leaving.current = false
      setLeave(null)
    })

    // Retour / Suivant : au `popstate`, l'adresse a déjà changé mais pas la page.
    // On revient à la nôtre avant qu'Inertia ne s'en mêle (`history_guard`), puis
    // on demande ; « Quitter » refait le même pas.
    let here = spot()
    let comingBack = false
    const offNavigate = router.on('navigate', () => {
      here = spot()
    })
    const release = holdHistory((event) => {
      if (leaving.current) return
      if (comingBack) {
        comingBack = false
        event.stopImmediatePropagation()
        return
      }
      // Une ancre dans la page (`#champ`) ne quitte rien.
      if (window.location.pathname + window.location.search === here.address) return
      event.stopImmediatePropagation()
      const steps = stepsFrom(here)
      comingBack = true
      window.history.go(-steps)
      setLeave(() => () => window.history.go(steps))
    })

    return () => {
      window.removeEventListener('beforeunload', unload)
      release()
      offVisit()
      offFailure()
      offNavigate()
    }
  }, [dirty])

  return (
    <Confirm
      open={leave !== null}
      title={wording.title}
      confirmLabel={wording.leave}
      cancelLabel={wording.stay}
      danger
      onConfirm={() => {
        if (!leave) return
        leaving.current = true
        leave()
      }}
      onCancel={() => setLeave(null)}
    >
      {wording.text}
    </Confirm>
  )
}

const visitAgain = ({ url, preserveScroll, preserveState, replace }: PendingVisit) =>
  router.visit(url, { preserveScroll, preserveState, replace })

// Où l'on est dans l'historique. Le rang vient de l'API Navigation ; un
// navigateur qui ne l'a pas : on suppose un Retour, de loin le plus courant.
type Spot = { address: string; rank: number | undefined }
const rank = () => (window as { navigation?: { currentEntry?: { index: number } | null } }).navigation?.currentEntry?.index
const spot = (): Spot => ({ address: window.location.pathname + window.location.search, rank: rank() })
function stepsFrom(here: Spot): number {
  const now = rank()
  return here.rank === undefined || now === undefined ? -1 : now - here.rank || -1
}
