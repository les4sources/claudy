// Calculs purs de la page d'un rassemblement (testés à part).
import type { AgendaList, PageProps, Point } from './types'

export type Progress = { done: number; total: number }

export function progressOf(lists: AgendaList[]): Progress {
  const items = lists.flatMap((list) => list.items)
  return { done: items.filter((item) => item.done).length, total: items.length }
}

// « on en est … » : chaque temps avec son article.
const WHERE: Record<string, string> = {
  atelier: 'à l’atelier',
  informations: 'aux informations',
  triage: 'au triage',
  decisions: 'aux décisions',
}

// La phrase sous le titre : quand, puis où en est l'ordre du jour.
export function agendaPhrase(lists: AgendaList[], statusKind: string): string {
  const { done, total } = progressOf(lists)
  if (total === 0) return 'Pas encore de point à l’ordre du jour.'
  if (done === total) return total === 1 ? 'Le point est traité.' : `Les ${total} points sont traités.`
  if (done === 0) {
    const points = total === 1 ? '1 point' : `${total} points`
    return statusKind === 'ok' ? `${points} à l’ordre du jour, aucun coché.` : `${points} à l’ordre du jour.`
  }
  const current = lists.find((list) => list.items.some((item) => !item.done))
  const where = current ? `, on en est ${WHERE[current.key] ?? `à « ${current.label} »`}` : ''
  return `${done} ${done === 1 ? 'point traité' : 'points traités'} sur ${total}${where}.`
}

// Le bouton principal : lancer, reprendre ou revoir la réunion.
export function meetingLabel(lists: AgendaList[], statusKind: string): string {
  const { done, total } = progressOf(lists)
  if (statusKind === 'ok' || (total > 0 && done === total)) return 'Revoir en mode réunion'
  return done > 0 ? 'Reprendre la réunion' : 'Lancer la réunion'
}

// Ce qui attend encore quelqu'un, pour la fenêtre de l'en-tête : les actions à
// faire et, une fois la réunion passée, les points restés sans suite. Avant la
// fin, un point pas traité est normal : la phrase le dit, la fenêtre se tait.
export function waitingOf({ gathering, options, lists, actions }: Pick<PageProps, 'gathering' | 'options' | 'lists' | 'actions'>): string[] | undefined {
  const over = gathering.status.kind === 'ok'
  const { done, total } = progressOf(lists)
  const openActions = options.actions ? actions.filter((action) => !action.done).length : 0
  const openPoints = over && options.agenda ? total - done : 0
  const waiting: string[] = []
  if (openActions > 0) waiting.push(openActions === 1 ? '1 action à faire' : `${openActions} actions à faire`)
  if (openPoints > 0) waiting.push(openPoints === 1 ? '1 point pas traité' : `${openPoints} points pas traités`)
  if (waiting.length > 0) return waiting
  return over && (options.actions || options.agenda) ? [] : undefined
}

// Les points dans l'ordre de la réunion, à plat (mode réunion).
export function flatPoints(lists: AgendaList[]): { point: Point; list: AgendaList }[] {
  return lists.flatMap((list) => list.items.map((point) => ({ point, list })))
}

// Le premier point pas encore traité : là où la réunion reprend.
export function resumeIndex(lists: AgendaList[]): number {
  const index = flatPoints(lists).findIndex(({ point }) => !point.done)
  return index === -1 ? 0 : index
}

// Nouvel ordre d'une liste après un glisser-déposer : `id` retiré de sa
// place et posé avant `beforeId` (ou à la fin).
export function reorderIds(ids: number[], id: number, beforeId: number | null): number[] {
  const rest = ids.filter((other) => other !== id)
  const at = beforeId === null ? rest.length : rest.indexOf(beforeId)
  rest.splice(at === -1 ? rest.length : at, 0, id)
  return rest
}
