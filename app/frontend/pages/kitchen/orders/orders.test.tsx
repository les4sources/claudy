import { router } from '@inertiajs/react'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import type { BoardData, Order, OrderFormData } from '../../../components/kitchen/types'
import { renderPage } from '../../../test/render_page'
import Index from './index'
import New from './new'

const order: Order = {
  id: 7,
  date: { main: 'Demain', sub: 'samedi 9 · midi' },
  moment: 'Midi',
  client: 'Chorale du Bocq',
  stay: null,
  origin: 'sans séjour · Accueil',
  label: 'Repas (midi ou soir)',
  trio: false,
  warnings: [],
  notes: null,
  people: 12,
  responsible: null,
  requestedAt: '2/01/27',
  stale: false,
  clientStatus: { kind: 'pre', label: 'Demande ferme' },
  reason: null,
  priceCents: null,
  waitingFor: null,
  explanation: null,
  muted: false,
  gestures: ['take', 'refuse'],
  menu: { attach: true, statuses: [], cancel: true, assign: 'Je m’en charge…', withdraw: false, shopping: false, deleteText: 'Supprimer la demande « Repas midi » ?' },
  urls: { edit: '/o/7/edit', refusal: '/o/7/refusal', status: '/o/7/status', assign: '/o/7/assign', accept: '/o/7/accept', attach: '/o/7/attach', shopping: '/o/7/courses', destroy: '/o/7' },
}

const board: BoardData = {
  today: 'Vendredi 8 janvier',
  view: 'kitchen',
  phrase: 'Rien à servir aujourd’hui.',
  waiting: ['1 demande à valider'],
  views: [{ label: 'Cuisine', href: '/kitchen/orders?view=kitchen', current: true, count: 1 }],
  filters: null,
  sections: [
    {
      status: 'to_validate',
      pill: { kind: 'todo', label: 'À valider' },
      title: '1 demande',
      hint: null,
      layout: 'table',
      columns: [
        { key: 'date', title: 'Date' },
        { key: 'client', title: 'Client' },
        { key: 'actions', title: '' },
      ],
      groups: [{ key: 'all', title: null, detail: null, orders: [order] }],
    },
  ],
  totalCents: null,
  archives: [],
  oldArchivesUrl: null,
  people: [{ id: 3, name: 'Camille Renard', initials: 'CR', tone: 'o', photoUrl: null }],
  urls: { board: '/kitchen/orders', newOrder: '/o/new', reporting: '/kitchen/reporting', staySearch: '/o/stay_search' },
}

const form: OrderFormData = {
  order: null,
  stay: null,
  contactLabel: '',
  origin: 'reception',
  history: [],
  options: {
    kinds: [{ value: 'repas', label: 'Repas', rateCents: 1500 }],
    moments: [],
    origins: [{ value: 'reception', label: 'Proposée par l’accueil' }],
    statuses: [{ value: 'requested', label: 'Demande ferme' }],
    people: [],
  },
  cook: null,
  gouterCents: 700,
  trioCents: 3500,
  deleteText: null,
  urls: { submit: '/kitchen/orders', board: '/kitchen/orders', staySearch: '/o/stay_search' },
}

afterEach(() => {
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
})

describe('La page Cuisine', () => {
  it('« Je m’en charge » fait toujours nommer quelqu’un', () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    renderPage(Index, board)
    fireEvent.click(screen.getByRole('button', { name: 'Je m’en charge' }))

    const dialog = screen.getByRole('dialog', { name: 'Qui s’en charge ?' })
    const confirm = within(dialog).getByRole('button', { name: 'Confier' }) as HTMLButtonElement
    expect(confirm.disabled).toBe(true)
    fireEvent.click(within(dialog).getByRole('button', { name: 'Camille Renard' }))
    fireEvent.click(confirm)

    expect(visit).toHaveBeenCalledWith('/o/7/assign', expect.objectContaining({ method: 'patch', data: { human_id: 3 } }))
  })

  it('annule avec un motif, jamais sans', () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    renderPage(Index, board)
    fireEvent.click(screen.getByRole('button', { name: 'Plus d’actions : Chorale du Bocq' }))
    fireEvent.click(screen.getByRole('menuitem', { name: 'Annuler la demande…' }))

    const dialog = screen.getByRole('dialog', { name: 'Annuler la demande' })
    fireEvent.click(within(dialog).getByRole('button', { name: 'Annuler la demande' }))
    expect(visit).not.toHaveBeenCalled()

    fireEvent.change(within(dialog).getByLabelText('Motif de l’annulation'), { target: { value: 'Groupe malade' } })
    fireEvent.click(within(dialog).getByRole('button', { name: 'Annuler la demande' }))
    expect(visit).toHaveBeenCalledWith('/o/7/status', expect.objectContaining({ data: { status: 'cancelled', cancellation_reason: 'Groupe malade' } }))
  })
})

describe('Nouvelle demande', () => {
  it('ouvre la grille du séjour trouvé et envoie les services cochés', async () => {
    const day = { date: '2027-01-08', weekday: 'ven', short: '8/1', label: 'vendredi 8 janvier', edge: 'arrivée' }
    vi.stubGlobal('fetch', vi.fn(async () => ({ ok: true, json: async () => [{ id: 42, label: 'Chorale du Bocq, du 8/1 au 8/1', group: null, contact: '', days: [day] }] })))
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, form)

    fireEvent.change(screen.getByLabelText('Séjour'), { target: { value: 'boc' } })
    await waitFor(() => screen.getByRole('button', { name: /Chorale du Bocq/ }))
    fireEvent.keyDown(screen.getByLabelText('Séjour'), { key: 'Enter' })
    fireEvent.click(screen.getByLabelText('Repas'))
    fireEvent.click(screen.getByLabelText('Midi du vendredi 8 janvier'))
    fireEvent.click(screen.getByRole('button', { name: 'Créer la demande' }))

    expect(post).toHaveBeenCalledOnce()
    expect(post.mock.calls[0][1]).toMatchObject({
      meal_order: { stay_id: 42, contact_label: '', origin: 'reception' },
      prestations: { 0: { kind: 'repas', people: '1', grid: { '2027-01-08': { midi: '1' } } } },
    })
  })

  it('n’envoie rien sans savoir pour qui ni quoi', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, form)
    fireEvent.click(screen.getByRole('button', { name: 'Créer la demande' }))

    expect(post).not.toHaveBeenCalled()
    expect(screen.getAllByText(/Choisis un séjour, ou dis pour qui/).length).toBeGreaterThan(0)
    expect(screen.getAllByText(/Choisis un type de prestation/).length).toBeGreaterThan(0)
  })
})
