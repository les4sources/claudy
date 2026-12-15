// Turbo et Inertia se partagent l'historique du navigateur.
//
// Sur un écran React, `<body data-turbo="false">` coupe Turbo Drive : les
// liens vers l'ancienne interface font un chargement complet. Dans l'autre
// sens, `turbo-visit-control: reload` et `data-turbo-track` forcent un
// chargement complet en arrivant sur un écran React. Reste le bouton
// « Précédent » : en revenant sur une entrée de l'historique posée par Turbo
// (`state.turbo`, sans `state.page`), Inertia tenterait de recharger l'ancienne
// page en XHR et afficherait son HTML dans une fenêtre d'erreur. On recharge
// la page à la place, avant qu'Inertia ne s'en mêle.
export function guardTurboHistory(win: Window = window): void {
  win.addEventListener('popstate', (event: PopStateEvent) => {
    const state = event.state as { page?: unknown; turbo?: unknown } | null
    if (state && state.turbo && !state.page) {
      event.stopImmediatePropagation()
      win.location.reload()
    }
  })
}
