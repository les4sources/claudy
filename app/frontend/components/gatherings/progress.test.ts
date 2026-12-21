import { describe, expect, it } from 'vitest'

import { agendaPhrase, meetingLabel, reorderIds, resumeIndex, waitingOf } from './progress'
import type { AgendaList, PageProps, Point } from './types'

const pt = (id: number, done = false): Point => ({
  id,
  title: `Point ${id}`,
  done,
  carrier: null,
  author: null,
  descriptionHtml: null,
  attachments: [],
  noteHtml: null,
  earlierNotes: [],
  urls: { update: '', toggle: '', move: '', note: '', newDecision: '' },
})

const lists = (infos: Point[], decisions: Point[]): AgendaList[] => [
  { key: 'atelier', label: 'Atelier', hint: '', items: [] },
  { key: 'informations', label: 'Informations', hint: '', items: infos },
  { key: 'triage', label: 'Triages', hint: '', items: [] },
  { key: 'decisions', label: 'Décisions', hint: '', items: decisions },
]

describe('agendaPhrase', () => {
  it('dit où en est la réunion', () => {
    expect(agendaPhrase(lists([pt(1, true), pt(2, true)], [pt(3)]), 'pre')).toBe(
      '2 points traités sur 3, on en est aux décisions.',
    )
  })

  it('accorde chaque temps', () => {
    const triage: AgendaList[] = [{ key: 'triage', label: 'Triage', hint: '', items: [pt(1, true), pt(2)] }]
    expect(agendaPhrase(triage, 'pre')).toBe('1 point traité sur 2, on en est au triage.')
  })

  it('parle d’un ordre du jour vide, pas commencé ou bouclé', () => {
    expect(agendaPhrase(lists([], []), 'wait')).toBe('Pas encore de point à l’ordre du jour.')
    expect(agendaPhrase(lists([pt(1)], []), 'wait')).toBe('1 point à l’ordre du jour.')
    expect(agendaPhrase(lists([pt(1, true)], [pt(2, true)]), 'ok')).toBe('Les 2 points sont traités.')
  })
})

describe('meetingLabel', () => {
  it('lance, reprend ou revoit la réunion', () => {
    expect(meetingLabel(lists([pt(1)], []), 'wait')).toBe('Lancer la réunion')
    expect(meetingLabel(lists([pt(1, true)], [pt(2)]), 'pre')).toBe('Reprendre la réunion')
    expect(meetingLabel(lists([pt(1)], []), 'ok')).toBe('Revoir en mode réunion')
  })
})

describe('resumeIndex', () => {
  it('reprend au premier point pas encore traité', () => {
    expect(resumeIndex(lists([pt(1, true), pt(2, true)], [pt(3)]))).toBe(2)
    expect(resumeIndex(lists([pt(1, true)], []))).toBe(0)
  })
})

describe('reorderIds', () => {
  it('pose le point avant un autre, ou à la fin', () => {
    expect(reorderIds([1, 2, 3], 3, 1)).toEqual([3, 1, 2])
    expect(reorderIds([1, 2, 3], 1, null)).toEqual([2, 3, 1])
  })
})

describe('waitingOf', () => {
  const page = (kind: 'pre' | 'ok', items: Point[], actionsDone: boolean[] = []) =>
    ({
      gathering: { status: { kind, label: '' } },
      options: { agenda: true, actions: true },
      lists: [{ key: 'triage', label: 'Triage', hint: '', items }],
      actions: actionsDone.map((done) => ({ done })),
    }) as unknown as PageProps

  it('ne compte les points pas traités qu’une fois la réunion passée', () => {
    expect(waitingOf(page('pre', [pt(1)]))).toBeUndefined()
    expect(waitingOf(page('ok', [pt(1), pt(2, true)]))).toEqual(['1 point pas traité'])
  })

  it('compte les actions encore à faire, à tout moment', () => {
    expect(waitingOf(page('pre', [], [false, false, true]))).toEqual(['2 actions à faire'])
  })

  it('dit que rien n’attend quand la réunion est passée et bouclée', () => {
    expect(waitingOf(page('ok', [pt(1, true)], [true]))).toEqual([])
  })
})
