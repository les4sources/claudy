import { router } from '@inertiajs/react'
import { fireEvent, screen, within } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import { EventAccounts, type EventAccountsProps } from '../events/EventAccounts'
import { EventForm, type EventFormProps } from './EventForm'

const fill = (label: string | RegExp, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } })
const press = (name: string) => fireEvent.click(screen.getByRole('button', { name }))

afterEach(() => vi.restoreAllMocks())

const person = (id: number, name: string) => ({ id, name, initials: name[0], tone: 'mint', photo: null }) as never

const form = (overrides: Partial<EventFormProps> = {}) =>
  ({
    persisted: false,
    urls: { index: '/events', submit: '/events' },
    event: {
      name: 'Concert', eventCategoryId: '4', url: '', startsAtDate: '', startsAtTime: '', endsAtDate: '', endsAtTime: '', attendees: '', salesAmountCents: 125050,
      teamId: '', organizerSharePercent: '', summary: '', location: '', priceText: '', videoUrl: '', notesHtml: '', publicDescriptionHtml: '', imageUrl: null, slug: '',
    },
    organizers: [{ id: 1, weight: 2 }],
    people: [person(1, 'Ana'), person(2, 'Bob')],
    categories: [{ value: '4', label: 'Concerts' }],
    teams: [],
    generalSharePercent: 70,
    summaryMax: 200,
    publishedPath: null,
    source: null,
    editor: { uploadUrl: '/up', blobUrl: '/blob' },
    ...overrides,
  }) as unknown as EventFormProps

describe('EventForm', () => {
  it('fait suivre la fin quand on choisit le début, et rend le montant intact', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(EventForm, form())
    fill('Du', '2027-03-20')
    expect((screen.getByLabelText('Au') as HTMLInputElement).value).toBe('2027-03-20')
    press('Ajouter l’événement')

    const { event } = post.mock.calls[0][1] as unknown as { event: Record<string, unknown> }
    expect(event).toMatchObject({ starts_at_date: '2027-03-20', ends_at_date: '2027-03-20', sales_amount: '1250.50' })
    expect(event.organizers).toEqual({ 1: { selected: '1', weight: '2' }, 2: { selected: '0', weight: '1' } })
  })

  it('refuse une fin avant le début', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(EventForm, form())
    fill('Du', '2027-03-20')
    fill('Au', '2027-03-19')
    press('Ajouter l’événement')
    expect(post).not.toHaveBeenCalled()
    expect(screen.getAllByText(/La fin vient après le début/).length).toBeGreaterThan(0)
  })
})

describe('EventAccounts', () => {
  const accounts = (overrides: Partial<EventAccountsProps> = {}): EventAccountsProps => ({
    revenue: { estimateCents: 100000, totalCents: 0, lines: [] },
    stays: [],
    sharing: { percent: 70, own: false, team: null, possible: true },
    costs: { totalCents: 0, lines: [], bookings: [] },
    settlement: { status: null, revenueCents: 0, fromEstimate: false, costsCents: 0, baseCents: 0, percent: 70, organizersCents: 0, houseCents: 0, totalCents: 0, lines: [] },
    urls: { edit: '/events/1/edit', costs: '/events/1/costs', settle: null, unallocated: null, payables: null },
    ...overrides,
  })

  it('ne barre l’estimation qu’une fois une recette rattachée', () => {
    renderPage(EventAccounts, { accounts: accounts() })
    expect(screen.getByText(/Estimation/).tagName).not.toBe('S')
    expect(screen.queryByRole('button', { name: 'Régler l’événement' })).toBeNull()
  })

  it('dit par qui l’organisateur est payé et lie sa facture', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    const line = {
      id: 1, person: person(1, 'Seb'), weight: 1, amountCents: 15540, transfer: { kind: 'wait' as const, label: 'À virer' }, payee: 'SPRL Domaine', invoice: null,
      invoicing: { url: '/link', choices: [{ value: '20', label: '2026-017' }] },
    }
    renderPage(EventAccounts, { accounts: accounts({ settlement: { ...accounts().settlement, status: { kind: 'wait', label: 'Réglé' }, lines: [line] } }) })
    expect(screen.getByText('payé via SPRL Domaine')).toBeTruthy()
    fireEvent.click(screen.getByLabelText('Facture de SPRL Domaine pour Seb'))
    fireEvent.mouseDown(screen.getByRole('option', { name: '2026-017' }))
    press('Lier à cette facture')
    fireEvent.click(within(screen.getByRole('dialog', { name: 'Lier cette part à la facture ?' })).getByRole('button', { name: 'Lier à cette facture' }))
    expect(post.mock.calls[0].slice(0, 2)).toEqual(['/link', { purchase_invoice_id: '20' }])
  })

  it('fige les frais une fois l’événement réglé', () => {
    const cost = { id: 1, label: 'Osier', amountCents: 18000, space: false, url: '/c/1' }
    const settled = { ...accounts().settlement, status: { kind: 'ok' as const, label: 'Réglé' } }
    renderPage(EventAccounts, { accounts: accounts({ costs: { totalCents: 18000, lines: [cost], bookings: [] }, settlement: settled }) })
    expect(screen.queryByLabelText('Nouveau frais')).toBeNull()
    expect(screen.queryByRole('button', { name: 'Modifier Osier' })).toBeNull()
  })
})
