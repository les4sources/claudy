// Le calcul en direct d'une session de batch cooking. Rails refait tous les
// montants à l'enregistrement (`Finance::RecordBatchCooking`) : ici, c'est
// l'aperçu qu'on compare à ce qu'on a sous les yeux, en cuisine.

export type CookState = {
  selected: boolean
  // La part tapée à la main ; null tant qu'elle se partage toute seule.
  typed: string | null
}

export const readNumber = (text: string) => {
  const value = text.trim().replace(',', '.')
  return /^\d+(\.\d+)?$/.test(value) ? Number(value) : 0
}

// LA RÈGLE DU PARTAGE : les cuisiniers se partagent à parts égales le nombre de
// PERSONNES servies, pas le nombre de portions (issue #307). Passer de 5 à 10
// repas double la facture des familles et ne change rien à ce qu'ils gagnent.
//
// Une part tapée à la main ne bouge plus ; le reste se répartit entre les
// autres, au millième de portion comme le modèle : cinq pour deux font 2,5.
export function shares(cooks: Record<number, CookState>, people: number): Record<number, string> {
  const selected = Object.entries(cooks).filter(([, cook]) => cook.selected)
  const free = selected.filter(([, cook]) => cook.typed === null)
  const reserved = selected.reduce((sum, [, cook]) => sum + (cook.typed === null ? 0 : readNumber(cook.typed)), 0)
  const left = Math.max(Math.round((people - reserved) * 1000), 0)
  const base = Math.floor(left / Math.max(free.length, 1))
  const rest = left - base * free.length

  const found: Record<number, string> = {}
  selected.forEach(([id, cook]) => {
    if (cook.typed !== null) found[Number(id)] = cook.typed
  })
  free.forEach(([id], index) => {
    const milli = base + (index < rest ? 1 : 0)
    found[Number(id)] = milli === 0 ? '' : String(milli / 1000).replace('.', ',')
  })
  return found
}
