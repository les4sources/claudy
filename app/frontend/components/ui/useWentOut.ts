import { useState } from 'react'

// La dernière chose qui attendait vient d'être réglée, ICI et maintenant :
// renvoie combien attendaient juste avant, sinon 0. Vrai seulement quand le
// compte tombe à zéro sous les yeux de la personne, jamais à l'ouverture d'un
// écran où rien n'attend. `subject` : la fiche affichée ; en changer remet à zéro.
export function useWentOut(count: number | undefined, subject: string): number {
  const [seen, setSeen] = useState({ count, subject, wentOut: 0 })
  if (seen.count === count && seen.subject === subject) return seen.wentOut
  const wentOut = seen.subject === subject && count === 0 ? (seen.count ?? 0) : 0
  setSeen({ count, subject, wentOut })
  return wentOut
}
