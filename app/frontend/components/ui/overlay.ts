import { useEffect, useState } from 'react'

// Où poser ce qui flotte (liste, menu, fenêtre accrochée, message).
//
// Une fenêtre ouverte par `showModal()` passe au-dessus de TOUTE la page, quel
// que soit le z-index, et rend le reste inerte : une liste posée dans <body>
// serait derrière elle, et sourde aux clics. Ce qui flotte se pose donc dans
// la fenêtre qui contient l'élément d'accroche, et dans <body> sinon.
export function overlayHost(anchor: Element | null | undefined): HTMLElement {
  return anchor?.closest<HTMLElement>('dialog[open]') ?? document.body
}

// La fenêtre la plus haute, pour un message qui n'est accroché à rien. Une
// fenêtre ouverte par-dessus une autre vient après elle dans la page.
function topDialog(): HTMLElement | null {
  const dialogs = document.querySelectorAll<HTMLElement>('dialog[open]')
  return dialogs[dialogs.length - 1] ?? null
}

// `null` = aucune fenêtre ouverte. Suivi seulement tant que `active`.
export function useTopDialog(active: boolean): HTMLElement | null {
  const [dialog, setDialog] = useState<HTMLElement | null>(null)
  useEffect(() => {
    if (!active) return
    const update = () => setDialog(topDialog())
    update()
    const observer = new MutationObserver(update)
    observer.observe(document.body, { subtree: true, childList: true, attributes: true, attributeFilter: ['open'] })
    return () => observer.disconnect()
  }, [active])
  return active ? dialog : null
}
