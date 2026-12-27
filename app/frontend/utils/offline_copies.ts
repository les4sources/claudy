import { router } from '@inertiajs/react'

// Aujourd'hui, l'Agenda et la Cuisine se relisent sans réseau : le service worker
// en garde la dernière page HTML reçue (`public/service-worker.js`). Un écran
// ouvert depuis la coquille arrive en JSON, sans page à garder ; on demande donc
// au service worker d'aller la chercher, au plus toutes les cinq minutes.
const READABLE_OFFLINE = ['/', '/aujourdhui', '/kitchen/orders']
const EVERY_MS = 5 * 60 * 1000

export function keepOfflineCopies(now: () => number = Date.now): () => void {
  const kept = new Map<string, number>()
  return router.on('success', ({ detail: { page } }) => {
    const { pathname, href } = new URL(page.url, window.location.origin)
    if (!READABLE_OFFLINE.includes(pathname) || now() - (kept.get(href) ?? -Infinity) < EVERY_MS) return
    kept.set(href, now())
    navigator.serviceWorker?.controller?.postMessage({ type: 'claudy:keep-page', url: href })
  })
}
