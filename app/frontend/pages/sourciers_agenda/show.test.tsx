import { fireEvent, screen, within } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import type { QuarterDay, QuarterProps } from '../../components/agenda/quarter_types'
import { renderPage } from '../../test/render_page'
import Show from './show'

const sendVisit = vi.hoisted(() => vi.fn())
vi.mock('../../utils/visits', async (original) => ({ ...(await original<object>()), sendVisit }))

const day = (date: string, change: Partial<QuarterDay> = {}): QuarterDay => ({
  date, number: Number(date.slice(-2)), weekday: 'Me', title: `Mercredi ${Number(date.slice(-2))} janvier`,
  monday: false, weekend: false, today: false, past: false, off: false, cycle: null, bars: [], labels: [], ...change,
})

const props: QuarterProps = {
  title: 'Janvier – mars 2027',
  jump: [{ label: 'Jan. – Mar.', href: '/sourciers/agenda?date=2027-01-01', current: true }],
  months: [
    {
      id: '2027-01',
      name: 'Janvier',
      days: [
        day('2027-01-20', {
          labels: [
            {
              id: 7, kind: 'moment', name: 'Tailler les haies', color: '#b45309', url: '/gatherings/7', time: '9h', endsOn: null,
              details: { category: 'Chantier', moment: 'Mercredi 20 janvier de 9h à 17h', location: 'Verger', notes: null },
            },
          ],
        }),
        day('2027-01-21'),
      ],
    },
  ],
  add: {
    url: '/gatherings/quick', newUrl: '/gatherings/new', from: '2027-01-01',
    groups: [{ label: 'Rassemblements', categories: [{ id: 2, name: 'Souper', color: '#a21caf', hour: '18h30' }] }],
  },
}

beforeEach(() => {
  sendVisit.mockReset()
  sendVisit.mockResolvedValue(undefined)
})

describe('Agenda des Sourciers', () => {
  it('décrit chaque moment au survol', () => {
    renderPage(Show, props)

    const tip = screen.getByRole('tooltip', { hidden: true })
    expect(tip.textContent).toContain('Chantier · Mercredi 20 janvier de 9h à 17h')
    expect(screen.getByRole('link', { name: /Tailler les haies/ }).getAttribute('aria-describedby')).toBe(tip.id)
  })

  it('ajoute un moment ce jour-là, en restant sur le trimestre', () => {
    renderPage(Show, props)
    fireEvent.click(screen.getByRole('button', { name: 'Ajouter un rassemblement, mercredi 21 janvier' }))
    fireEvent.click(within(screen.getByRole('dialog')).getByRole('button', { name: /Souper/ }))

    expect(sendVisit).toHaveBeenCalledWith('post', '/gatherings/quick', { category_id: 2, date: '2027-01-21', from: '2027-01-01' })
  })

  it('ne propose rien à ajouter à qui lit seulement', () => {
    renderPage(Show, { ...props, add: null })

    expect(screen.queryByRole('button', { name: /Ajouter/ })).toBeNull()
  })
})
