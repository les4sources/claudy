// La fiche d'un séjour s'ouvre dans la même modale que sur l'agenda. Elle est
// encore en Slim (`stays#show?modal=1`, contrôleur Stimulus `stay-details`) :
// `StayModal` entoure l'écran et pose le <dialog>, un lien avec `OPEN_STAY`
// l'ouvre. À remplacer par la fiche React quand elle sera portée.
//
// `data-turbo="true"` : la page React coupe Turbo, la fiche en a besoin (ses
// formulaires répondent en Turbo Stream).
import { router } from '@inertiajs/react'
import { memo, useLayoutEffect, useRef, type AnchorHTMLAttributes, type ReactNode } from 'react'

export const OPEN_STAY = { 'data-action': 'stay-details#open' } as AnchorHTMLAttributes<HTMLAnchorElement>

export function StayModal({ children }: { children: ReactNode }) {
  const root = useRef<HTMLDivElement>(null)

  // Au retour d'un formulaire, `?open_stay=12` rouvre la fiche (Stimulus) et
  // quitte l'adresse par Inertia : écrite à côté de lui, elle reviendrait.
  // Avant la peinture : Stimulus se branche juste après.
  useLayoutEffect(() => {
    const host = root.current
    const clean = (event: Event) => {
      event.preventDefault()
      const { url } = (event as CustomEvent<{ url: string }>).detail
      // Une fois la page posée : Inertia ne redessine pas en plein montage.
      setTimeout(() => router.replace({ url, preserveState: true, preserveScroll: true }))
    }
    host?.addEventListener('stay-details:reopen', clean)
    return () => host?.removeEventListener('stay-details:reopen', clean)
  }, [])

  return (
    <div data-controller="stay-details" ref={root}>
      {children}
      <StayDialog />
    </div>
  )
}

// Rendu une seule fois : son contenu appartient à Stimulus, pas à React.
const StayDialog = memo(function StayDialog() {
  return (
    <dialog
      className="rounded-lg p-0 shadow-xl w-full max-w-5xl max-h-[90vh] overflow-y-auto backdrop:bg-black/40"
      data-stay-details-target="dialog"
      data-turbo="true"
      aria-label="Fiche du séjour"
    >
      <div data-stay-details-target="content" />
    </dialog>
  )
})
