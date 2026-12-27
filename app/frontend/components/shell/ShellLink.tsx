import { router } from '@inertiajs/react'
import type { AnchorHTMLAttributes, MouseEvent } from 'react'

// Un lien de la coquille : une visite Inertia, la barre reste en place et seul
// l'écran change. Sans réseau, on laisse le navigateur charger la page : le
// service worker a peut-être une copie d'Aujourd'hui, de l'Agenda ou de la
// Cuisine (`public/service-worker.js`).
export function ShellLink({ onClick, ...props }: AnchorHTMLAttributes<HTMLAnchorElement> & { href: string }) {
  return (
    <a
      {...props}
      onClick={(event) => {
        onClick?.(event)
        if (event.defaultPrevented || opensElsewhere(event) || navigator.onLine === false) return
        event.preventDefault()
        router.visit(props.href)
      }}
    />
  )
}

const opensElsewhere = (event: MouseEvent) => event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey
