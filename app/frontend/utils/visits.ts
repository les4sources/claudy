import type { Method, RequestPayload, VisitOptions } from '@inertiajs/core'
import { router } from '@inertiajs/react'

// Options de visite Inertia partagées par les écrans React.

// Un geste sur la page (cocher, renommer, déplacer) : on reste où l'on est,
// sans perdre ce qui est ouvert ni la position de défilement. Le contrôleur
// Rails répond par `redirect_to` vers la page, qui se recharge en JSON.
export const keep = { preserveScroll: true, preserveState: true } as const

// Même chose, mais l'état local repart des nouvelles props (un formulaire qui
// doit se vider après l'envoi, une liste qui change de forme).
export const keepScroll = { preserveScroll: true } as const

// Un geste qu'on ATTEND : la promesse aboutit quand Rails a dit oui, et échoue
// sinon (connexion coupée, erreurs, refus en `alert`). C'est elle qu'un bloc
// comme `Thread` attend avant de vider ce qui a été tapé.
export function sendVisit(
  method: Exclude<Method, 'get'>,
  url: string,
  data: RequestPayload = {},
  options: Omit<VisitOptions, 'method' | 'data' | 'onFinish'> = {},
): Promise<void> {
  return new Promise((resolve, reject) => {
    let accepted = false
    router.visit(url, {
      ...keep,
      ...options,
      method,
      data,
      onSuccess: (page) => {
        accepted = !page.flash?.alert
        return accepted ? options.onSuccess?.(page) : undefined
      },
      onFinish: () => (accepted ? resolve() : reject(new Error('Envoi refusé ou interrompu'))),
    })
  })
}
