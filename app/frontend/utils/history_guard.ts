// Retenir les boutons Retour / Suivant (le temps de demander « Quitter sans
// enregistrer ? »).
//
// Sur `window`, Chrome appelle les écouteurs de `popstate` dans l'ordre où ils
// ont été inscrits, `capture` ou pas. Une garde posée par un écran arriverait
// donc après Inertia, qui a déjà changé de page. L'écouteur est inscrit une
// fois, AVANT `createInertiaApp` ; l'écran lui confie ce qu'il faut faire.
type Guard = (event: PopStateEvent) => void

let current: Guard | null = null

export function installHistoryGuard(win: Window = window): void {
  win.addEventListener('popstate', (event) => current?.(event))
}

// Rend de quoi lâcher prise.
export function holdHistory(guard: Guard): () => void {
  current = guard
  return () => {
    if (current === guard) current = null
  }
}
