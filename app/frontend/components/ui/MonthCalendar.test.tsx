import { fireEvent, render, screen } from '@testing-library/react'
import type { ReactNode } from 'react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

const visit = vi.hoisted(() => vi.fn())
vi.mock('@inertiajs/react', () => ({
  Link: ({ preserveScroll: _scroll, preserveState: _state, children, ...rest }: Record<string, unknown> & { children: ReactNode }) => <a {...rest}>{children}</a>,
  router: { visit },
}))

import { monthWeeks, rangeLabel, sameDayIn } from '../../utils/month'
import { weekPieces } from './calendar_lanes'
import { MonthCalendar, type CalendarEvent } from './MonthCalendar'

const EVENTS: CalendarEvent[] = [
  { id: 1, title: 'Famille Dupont', icon: 'bed', start: '2027-01-08', end: '2027-01-12', overnight: true, status: { kind: 'ok', label: 'Confirmé' }, href: '/stays/1' },
  { id: 2, title: 'Repas du samedi', icon: 'utensils', start: '2027-01-09', status: { kind: 'todo', label: 'À valider' } },
  { id: 3, title: 'Balade', icon: 'compass', start: '2027-01-09' },
]
const calendar = (props = {}) => (
  <MonthCalendar month="2027-01" today="2027-01-14" events={EVENTS} hrefFor={(month, day) => `?mois=${month}${day ? `&jour=${day}` : ''}`} {...props} />
)

describe('Le découpage du mois', () => {
  it('donne des semaines entières, du lundi au dimanche', () => {
    const weeks = monthWeeks('2027-01')
    expect(weeks[0][0]).toBe('2026-12-28')
    expect(weeks.at(-1)?.[6]).toBe('2027-01-31')
    expect(monthWeeks('2027-02')).toHaveLength(4)
    expect(monthWeeks('2027-05')).toHaveLength(6)
  })

  it('tient sur le dernier jour d’un mois plus court', () => {
    expect(sameDayIn('2027-01-31', '2027-02')).toBe('2027-02-28')
    expect(rangeLabel('2027-01-30', '2027-02-01')).toBe('du 30 janvier au 1er février')
  })

  it('pose un départ et une arrivée du même jour sur la même rangée', () => {
    const [first, second] = weekPieces(
      [
        { id: 1, start: '2027-01-04', end: '2027-01-06', overnight: true },
        { id: 2, start: '2027-01-06', end: '2027-01-08', overnight: true },
      ],
      '2027-01-04',
    )
    expect([first.from, first.to, first.lane]).toEqual([2, 5, 0])
    expect([second.from, second.to, second.lane]).toEqual([6, 9, 0])
  })
})

describe('MonthCalendar', () => {
  beforeEach(() => visit.mockClear())

  it('dit l’état et les dates de chaque ruban, et sa suite la semaine d’après', () => {
    render(calendar())
    expect(screen.getAllByRole('link', { name: /Famille Dupont.*confirmé.*du 8 au 12 janvier/ })).toHaveLength(2)
    expect(screen.getByRole('link', { name: /du 8 au 12 janvier, suite/ })).toBeTruthy()
  })

  it('compte ce qui attend, dans le jour et derrière « + n autres »', () => {
    render(calendar({ maxLanes: 1 }))
    expect(screen.getByRole('link', { name: 'Samedi 9 janvier, 3 choses, dont 1 qui attend' })).toBeTruthy()
    expect(screen.getByRole('link', { name: '2 autres, dont 1 qui attend, samedi 9 janvier' }).className).toContain('is-todo')
  })

  it('se parcourt aux flèches avec un seul arrêt de tabulation, et change de mois au bord', () => {
    render(calendar())
    const days = document.querySelectorAll<HTMLElement>('[data-day]')
    expect([...days].filter((day) => day.tabIndex === 0).map((day) => day.dataset.day)).toEqual(['2027-01-14'])
    document.querySelector<HTMLElement>('[data-day="2027-01-14"]')?.focus()
    const down = () => fireEvent.keyDown(document.activeElement as HTMLElement, { key: 'ArrowDown' })
    down()
    expect((document.activeElement as HTMLElement).dataset.day).toBe('2027-01-21')
    down()
    down()
    expect(visit).toHaveBeenCalledWith('?mois=2027-02&jour=2027-02-04', expect.anything())
  })

  it('ouvre la liste du jour choisi, ou dit qu’il n’y a rien', () => {
    const { rerender } = render(calendar({ day: '2027-01-12' }))
    expect(document.querySelector('.ui-cal-p')?.textContent).toContain('départ ce jour-là')
    rerender(calendar({ day: '2027-01-20' }))
    expect(screen.getByText('Rien ce jour-là.')).toBeTruthy()
    rerender(calendar({ month: '2027-05' }))
    expect(screen.getByText('Rien en mai 2027.')).toBeTruthy()
    expect(screen.queryByRole('list', { name: 'Légende' })).toBeNull()
  })
})
