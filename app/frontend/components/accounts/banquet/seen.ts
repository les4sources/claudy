// Le banquet d'une session ne se joue qu'une fois : Inertia garde les données
// de la page dans l'historique, et « Précédent » le relancerait.
const KEY = 'claudy:banquet'
let last: string | null = null

export function alreadySeen(sessionId: number): boolean {
  try {
    return (window.sessionStorage.getItem(KEY) ?? last) === String(sessionId)
  } catch {
    return last === String(sessionId)
  }
}

export function markSeen(sessionId: number): void {
  last = String(sessionId)
  try {
    window.sessionStorage.setItem(KEY, last)
  } catch {
    // Navigation privée : la mémoire de la page suffit.
  }
}
