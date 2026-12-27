import type { PendingVisit } from '@inertiajs/core'
import { router } from '@inertiajs/react'

// Une page qui n'est pas un écran React répond à une visite Inertia : la session
// est finie (Devise renvoie vers la connexion), une page à imprimer, une erreur
// de Rails. Inertia montrerait son HTML dans une fenêtre ; on l'ouvre pour de
// bon. Seulement pour un changement de page : un envoi ne se rejoue pas, et un
// morceau d'écran qui échoue ne doit pas emporter la saisie en cours.
export function fullLoadWhenNotInertia(go: (url: string) => void = (url) => window.location.assign(url)): () => void {
  let going: PendingVisit | null = null
  const offs = [
    router.on('start', ({ detail: { visit } }) => {
      if (changesPage(visit)) going = visit
      else if (visit.method !== 'get') going = null
    }),
    router.on('finish', ({ detail: { visit } }) => {
      if (going && visit.url.href === going.url.href) going = null
    }),
    router.on('httpException', ({ detail: { response } }) => {
      if (!going || response.headers['x-inertia']) return
      go(going.url.href)
      return false
    }),
  ]
  return () => offs.forEach((off) => off())
}

const changesPage = (visit: PendingVisit) => visit.method === 'get' && !visit.prefetch && !visit.async && visit.only.length === 0 && visit.except.length === 0
