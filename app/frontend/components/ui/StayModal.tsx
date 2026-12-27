// La fiche d'un séjour s'ouvre dans le même panneau partout (`StaySheet`, montée
// par le contrôleur Stimulus `stay-details`, présent aussi sur les écrans Slim) :
// `StayModal` entoure l'écran et pose le <dialog>, un lien avec `OPEN_STAY`
// l'ouvre.
import { router } from '@inertiajs/react'
import { memo, useLayoutEffect, useRef, type ReactNode } from 'react'

// `className` seulement pour le type : le lien peut être un `<a>` ou un `Button`.
export const OPEN_STAY = { 'data-action': 'stay-details#open' } as { className?: string }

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

// Rendu une seule fois : son contenu est une racine React à part (`stays/mount.tsx`).
const StayDialog = memo(function StayDialog() {
  return (
    <dialog
      className="rounded-lg p-0 shadow-xl w-full max-w-5xl max-h-[90vh] overflow-y-auto backdrop:bg-black/40"
      data-stay-details-target="dialog"
      aria-label="Fiche du séjour"
    >
      <div data-stay-details-target="content" />
    </dialog>
  )
})
