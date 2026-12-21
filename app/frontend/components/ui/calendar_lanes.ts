import { addDays, daysBetween } from '../../utils/month'

export type Span = { id: string | number; start: string; end?: string; overnight?: boolean }

// Un morceau de ruban dans UNE semaine : ses colonnes, en demi-journées (1 à
// 14), et la rangée où il tient. `before` / `after` : il vient de la semaine
// d'avant, il continue dans la suivante.
export type Piece<T> = { event: T; from: number; to: number; lane: number; before: boolean; after: boolean }

export const lastDay = (event: Span) => (event.end && event.end > event.start ? event.end : event.start)
export const isOn = (event: Span, day: string) => event.start <= day && lastDay(event) >= day

// Range les rubans d'une semaine : ce qui commence d'abord, puis le plus long,
// chacun sur la première rangée libre. Une nuitée va du milieu de l'arrivée au
// milieu du départ : un départ et une arrivée le même jour tiennent côte à côte.
export function weekPieces<T extends Span>(events: T[], monday: string): Piece<T>[] {
  const sunday = addDays(monday, 6)
  const free: number[] = []
  return events
    .filter((event) => event.start <= sunday && lastDay(event) >= monday)
    .sort((a, b) => a.start.localeCompare(b.start) || lastDay(b).localeCompare(lastDay(a)))
    .map((event) => {
      const nights = event.overnight && lastDay(event) > event.start
      const from = daysBetween(monday, event.start) * 2 + (nights ? 2 : 1)
      const to = daysBetween(monday, lastDay(event)) * 2 + (nights ? 1 : 2)
      return { event, from: Math.max(from, 1), to: Math.min(to, 14), before: from < 1, after: to > 14 }
    })
    .map((piece) => {
      let lane = free.findIndex((until) => until < piece.from)
      if (lane === -1) lane = free.length
      free[lane] = piece.to
      return { ...piece, lane }
    })
}
