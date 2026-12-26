import { screen, within } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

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
  roles: [],
  myRoles: [],
  cycle: null,
  urls: { newStay: null, newExpenseReport: null, agenda: '/', kitchen: null, dashboard: '/dashboard', planning: null, cycle: null },
}

const card = (name: string) => screen.getByRole('heading', { name: new RegExp(name) }).closest('section, div.ui-card') as HTMLElement

describe("Aujourd'hui", () => {
  it('ouvre un séjour dans la modale, pas un événement', () => {
    renderPage(Today, props)

    const stay = screen.getByRole('link', { name: 'Les Scouts' })
    expect(stay.getAttribute('href')).toBe('/stays/12')
    expect(stay.dataset.action).toBe('stay-details#open')
    // La fiche est en Slim : elle a besoin de Turbo, que la page coupe.
    const host = stay.closest('[data-controller="stay-details"]')!
    expect(host.querySelector('dialog[data-stay-details-target="dialog"][data-turbo="true"]')).toBeTruthy()
    expect(screen.queryByRole('link', { name: 'Fête du four' })).toBeNull()
  })

  it('cache l’invitation à installer tant que Stimulus ne la montre pas', () => {
    renderPage(Today, props)
    expect(document.querySelector('.ui-install[hidden][data-controller="pwa-install"]')).toBeTruthy()
  })

  it('retire les cartes et les boutons que le compte n’ouvre pas', () => {
    renderPage(Today, props)
    for (const title of ['À traiter', 'Pour toi', 'Mon cycle']) expect(screen.queryByRole('heading', { name: new RegExp(title) })).toBeNull()
    expect(screen.queryByRole('link', { name: 'Nouveau séjour' })).toBeNull()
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
