import { act, fireEvent, screen, within } from '@testing-library/react'
import { describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import Today, { type Props } from './today'

const props: Props = {
  dateLabel: 'Samedi 10 octobre',
  phrase: 'Bonjour, Malau. Journée calme.',
  figures: {
    arrivals: { value: 1, sub: '24 personnes' },
    departures: { value: 0, sub: 'aucun' },
    staying: { value: 24, sub: '1 groupe' },
    dinner: { value: 0, sub: 'pas de repas' },
  },
  entries: [
    { time: '16h', kind: 'Arrivée', icon: 'in', title: 'Les Scouts', detail: '2 nuits', stayUrl: '/stays/12', status: { kind: 'pre', label: 'Pré-confirmé' } },
    { time: '18h', kind: 'Événement', icon: 'star', title: 'Fête du four', detail: null, stayUrl: null, status: null },
  ],
  meals: [],
  forMe: null,
  todos: null,
  roles: { today: [], yesterday: [], tomorrow: [] },
  cycle: null,
  urls: { newExpenseReport: null, newMissionReport: null, agenda: '/', kitchen: null, dashboard: '/dashboard', planning: null, cycle: null },
}

const card = (name: string) => screen.getByRole('heading', { name: new RegExp(name) }).closest('section, div.ui-card') as HTMLElement

describe("Aujourd'hui", () => {
  it('ouvre un séjour dans la modale, pas un événement', () => {
    renderPage(Today, props)

    const stay = screen.getByRole('link', { name: 'Les Scouts' })
    expect(stay.getAttribute('href')).toBe('/stays/12')
    fireEvent.click(stay)
    expect(screen.getByRole('dialog', { name: 'Fiche du séjour' })).toBeTruthy()
    expect(screen.queryByRole('link', { name: 'Fête du four' })).toBeNull()
  })

  it('invite à installer quand le navigateur le propose, jusqu’à « Plus tard »', () => {
    renderPage(Today, props)
    expect(screen.queryByText('Claudy sur ton téléphone')).toBeNull()
    act(() => {
      Object.assign(window, { claudyInstallPrompt: { prompt: vi.fn(), userChoice: Promise.resolve() } })
      window.dispatchEvent(new CustomEvent('claudy:installable'))
    })
    expect(screen.getByRole('button', { name: 'Installer' })).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Plus tard' }))
    expect(screen.queryByText('Claudy sur ton téléphone')).toBeNull()
    expect(localStorage.getItem('claudy:install-dismissed')).toBe('1')
  })

  it('retire les cartes et les boutons que le compte n’ouvre pas', () => {
    renderPage(Today, props)
    for (const title of ['À traiter', 'Pour toi', 'Mon cycle']) expect(screen.queryByRole('heading', { name: new RegExp(title) })).toBeNull()
    expect(screen.queryByRole('link', { name: /^Note de/ })).toBeNull()
    expect(screen.queryByText('Ouvrir la cuisine')).toBeNull()
  })

  it('laisse répondre à la cuisine depuis « Pour toi »', () => {
    renderPage(Today, {
      ...props,
      forMe: {
        kitchen: [{ id: 3, title: 'Goûter · Chorale', detail: '18 couverts', acceptUrl: '/kitchen/orders/3/accept', refuseUrl: '/kitchen/orders/3/refusal/new' }],
        items: [{ icon: 'bell', title: 'Un message', detail: null, href: '/notifications/1' }],
      },
    })
    const mine = within(card('Pour toi'))
    expect(mine.getByRole('button', { name: 'Ok !' })).toBeTruthy()
    expect(mine.getByRole('link', { name: 'Pas possible' }).getAttribute('href')).toBe('/kitchen/orders/3/refusal/new')
    expect(mine.getByRole('link', { name: /Un message/ }).getAttribute('href')).toBe('/notifications/1')
  })

  it('dit « rien en attente » quand la file est vide', () => {
    renderPage(Today, { ...props, todos: [] })
    expect(screen.getByText('Rien en attente')).toBeTruthy()
  })
})
