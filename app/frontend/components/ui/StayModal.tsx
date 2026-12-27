// La fiche d'un séjour s'ouvre dans le même panneau partout : `StayModal`
// entoure l'écran, un lien avec `OPEN_STAY` l'ouvre. Ctrl ou ⌘ + clic garde le
// geste du navigateur : la fiche en page, dans un nouvel onglet.
import { router } from '@inertiajs/react'
import { lazy, Suspense, useEffect, useState, type HTMLAttributes, type MouseEvent, type ReactNode } from 'react'

import { Overlay } from './Dialog'

// Chargée à la première ouverture : aucun écran ne la porte d'avance.
const StayPanel = lazy(async () => ({ default: (await import('../stays/StayPanel')).StayPanel }))

// `className` seulement pour le type : le lien peut être un `<a>` ou un `Button`.
export const OPEN_STAY = { 'data-open-stay': '' } as { className?: string }

// Toute une ligne de tableau ouvre la fiche, sauf ce qui s'y clique déjà.
export const openStayRow = (url: string) => ({ 'data-stay-row': url }) as HTMLAttributes<HTMLTableRowElement>

export function StayModal({ children }: { children: ReactNode }) {
  const [url, setUrl] = useState<string | null>(null)

  // Au retour d'un formulaire, `?open_stay=12` rouvre la fiche et quitte
  // l'adresse : ni un rechargement ni un Retour ne la rouvriront.
  useEffect(() => {
    const address = new URL(window.location.href)
    const id = address.searchParams.get('open_stay')
    if (!id || !/^\d+$/.test(id)) return
    setUrl(`/stays/${id}`)
    address.searchParams.delete('open_stay')
    // Une fois la page posée : Inertia ne redessine pas en plein montage.
    const timer = setTimeout(() =>
      router.replace({ url: address.pathname + address.search + address.hash, preserveState: true, preserveScroll: true }),
    )
    return () => clearTimeout(timer)
  }, [])

  const open = (event: MouseEvent) => {
    const wanted = askedStay(event)
    if (!wanted) return
    event.preventDefault()
    setUrl(new URL(wanted, window.location.origin).pathname)
  }

  return (
    <div onClick={open}>
      {children}
      {url && (
        <Overlay className="ui-sd-panel" label="Fiche du séjour" onClose={() => setUrl(null)}>
          <Suspense>
            <StayPanel key={url} url={url} onClose={() => setUrl(null)} />
          </Suspense>
        </Overlay>
      )}
    </div>
  )
}

function askedStay(event: MouseEvent): string | null {
  if (event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return null
  const target = event.target as Element
  const link = target.closest<HTMLAnchorElement>('a[data-open-stay]')
  if (link) return link.href
  // Le lien, la liste ou le bouton posés dans la ligne gardent leur rôle.
  if (target.closest('a, button, select, input, label, dialog')) return null
  return target.closest<HTMLElement>('[data-stay-row]')?.dataset.stayRow ?? null
}
