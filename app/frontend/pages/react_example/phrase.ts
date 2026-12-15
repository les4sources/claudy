// Fonctions de l'écran d'exemple, hors du fichier de la page : un module de
// page n'exporte que son composant, sinon le Fast Refresh de React recharge
// toute la page au lieu de garder l'état (docs/ecrans-react.md).

export function phraseFor(count: number, days: number): string {
  if (count === 0) return `aucune arrivée dans les ${days} prochains jours`
  if (count === 1) return `une arrivée dans les ${days} prochains jours`
  return `${count} arrivées dans les ${days} prochains jours`
}

export function fold(text: string): string {
  return text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
}
