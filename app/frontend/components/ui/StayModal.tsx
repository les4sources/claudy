// La fiche d'un séjour s'ouvre dans la même modale que sur l'agenda. Elle est
// encore en Slim (`stays#show?modal=1`, contrôleur Stimulus `stay-details`) :
// `StayModal` entoure l'écran et pose le <dialog>, un lien avec `OPEN_STAY`
// l'ouvre. À remplacer par la fiche React quand elle sera portée.
//
// `data-turbo="true"` : la page React coupe Turbo, la fiche en a besoin (ses
// formulaires répondent en Turbo Stream).
import { memo, type AnchorHTMLAttributes, type ReactNode } from 'react'

export const OPEN_STAY = { 'data-action': 'stay-details#open' } as AnchorHTMLAttributes<HTMLAnchorElement>

export function StayModal({ children }: { children: ReactNode }) {
  return (
    <div data-controller="stay-details">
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
