import { render, screen } from '@testing-library/react'
import { expect, test } from 'vitest'

import { renderPage } from '../../test/render_page'
import OnCall from '../../pages/on_call/show'
import { DailyTraffic } from './DailyTraffic'
import { DayStrip } from './DayStrip'
import { Donut } from './Donut'
import { roundCeiling, shareOf, shortEuros } from './scale'
import { StackedBars } from './StackedBars'

const months = (values: Record<number, number>) => Array.from({ length: 12 }, (_, index) => values[index] ?? 0)

test('l’axe s’arrête sur un chiffre rond', () => {
  expect([3_847, 1_000, 0, 23, 60].map(roundCeiling)).toEqual([5_000, 1_000, 0, 25, 100])
  expect(shortEuros(85_000)).toBe('850 €')
  expect(shortEuros(250_000)).toBe('2,5 k€')
  expect(shareOf(1, 0)).toBe('—')
})

test('les barres empilent les hébergements et la légende porte les totaux', () => {
  const { container } = render(
    <StackedBars
      year={2026}
      series={[
        { label: 'La Chevêche', color: '#0d9488', monthlyCents: months({ 0: 10_000, 11: 20_000 }) },
        { label: 'La Hulotte', color: '#7c3aed', monthlyCents: months({ 0: 5_000 }) },
      ]}
    />,
  )
  const bars = [...container.querySelectorAll('rect')]
  expect(bars).toHaveLength(3)
  // La Hulotte se pose sur La Chevêche, elle ne la recouvre pas.
  const [first, second] = bars.map((bar) => ({ y: Number(bar.getAttribute('y')), height: Number(bar.getAttribute('height')) }))
  expect(second.y + second.height).toBeCloseTo(first.y)
  expect(screen.getByText('85,7 %')).toBeTruthy()
})

test('une année sans revenu le dit, sans dessin', () => {
  const { container } = render(<StackedBars year={2019} series={[]} />)
  expect(container.textContent).toContain('Aucun revenu d’hébergement enregistré pour 2019')
  expect(container.querySelector('svg')).toBeNull()
})

test('l’anneau garde dans sa légende une part pas encore encodée', () => {
  const bar = { label: 'Bar', color: '#7c3aed', amountCents: 0, note: 'pas encore encodé en comptabilité' }
  const { container, rerender } = render(<Donut year={2026} slices={[{ label: 'Hébergements', color: '#0d9488', amountCents: 7_500 }, bar]} />)
  expect(container.querySelectorAll('circle')).toHaveLength(1)
  expect(screen.getByText('pas encore encodé en comptabilité')).toBeTruthy()

  rerender(<Donut year={2026} slices={[bar]} />)
  expect(container.querySelector('svg')).toBeNull()
  expect(screen.getByText('pas encore encodé en comptabilité')).toBeTruthy()
})

test('le trafic dit son vide, et sinon dessine deux barres par jour', () => {
  const day = { day: '3 octobre', weekday: 'samedi', visits: 0, pageviews: 0 }
  const { container, rerender } = render(<DailyTraffic days={[day]} />)
  expect(container.textContent).toBe('Aucune visite enregistrée sur cette période.')
  rerender(<DailyTraffic days={[day, { ...day, day: '4 octobre', visits: 2, pageviews: 5 }]} />)
  expect(container.querySelectorAll('rect')).toHaveLength(4)
  expect(screen.getByRole('img').getAttribute('aria-label')).toBe('Trafic du 3 octobre au 4 octobre : 2 visites et 5 pages vues.')
})

test('la bande d’un mois se lit en toutes lettres', () => {
  render(<DayStrip days={[{ busy: true, weekend: false }, { busy: false, weekend: true }]} />)
  expect(screen.getByRole('img').getAttribute('aria-label')).toBe('1 jour sur 2 occupé')
})

test('la ligne de garde ne propose de sonner que chez qui a un numéro', () => {
  const person = (name: string) => ({ name, initials: name[0], tone: 'y', photoUrl: null })
  const watcher = (id: number, name: string, ringing: boolean, reachable: boolean) => ({ id, person: person(name), ringing, reachable, url: `/garde/${id}` })
  renderPage(OnCall, {
    handoverHour: 7,
    now: { from: 'samedi 26 décembre', to: 'dimanche 27 décembre', onCall: { person: person('Ana'), phone: '+32 470 11 11 11' }, backup: null, fallback: null },
    settings: { number: null, token: true, account: true },
    days: [{ date: '2026-12-26', label: 'Samedi 26 décembre', backup: null, watchers: [watcher(1, 'Ana', true, true), watcher(2, 'Bob', false, true), watcher(3, 'Cléo', false, false)] }],
    calls: [],
    urls: { update: '/ligne-de-garde', agenda: '/' },
  })
  expect(screen.getByText('Ana décroche en ce moment.')).toBeTruthy()
  expect(screen.getAllByRole('button', { name: /Faire sonner/ })).toHaveLength(1)
  expect(screen.getByText('Pas de numéro')).toBeTruthy()
  expect(screen.getByText(/TWILIO_PHONE_NUMBER/)).toBeTruthy()
})
