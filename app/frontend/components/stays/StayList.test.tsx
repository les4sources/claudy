import { router } from '@inertiajs/react'
import { act, fireEvent, screen, within } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import BarSheet, { type Props as BarSheetProps } from '../../pages/stay_bar_sheets/show'
import Index, { type Props as IndexProps, type StayRow } from '../../pages/stays/index'
import PreConfirm from '../../pages/stays/pre_confirm'
import Refuse from '../../pages/stays/refuse'
import { renderPage } from '../../test/render_page'

afterEach(() => vi.restoreAllMocks())

const press = (name: string | RegExp) => fireEvent.click(screen.getByRole('button', { name }))
const text = () => document.body.textContent?.replace(/\s/g, ' ')

const stay = (id: number, overrides: Partial<StayRow> = {}): StayRow => ({
  id, url: `/stays/${id}`, name: `Client ${id}`, email: null, platform: null, referral: null, month: 'Octobre 2026', dates: '2 → 4 octobre',
  status: { kind: 'ok', label: 'Confirmé' }, canceled: false, deadline: null, category: '', categoryUrl: `/stays/${id}/update_category`,
  composition: [], totalCents: 42000, dueCents: 0, settled: true, invoice: null, ...overrides,
})

const list = (overrides: Partial<IndexProps> = {}): IndexProps => ({
  stays: [stay(1), stay(2, { dueCents: 10000, settled: false, composition: ['lodging', 'kitchen'] }), stay(3, { month: 'Novembre 2026', category: 'family' })],
  dueCents: null, query: '', number: null, filtered: true,
  period: { year: 2026, previous: '/stays?year=2025', next: '/stays?year=2027', today: null, quarters: [{ label: 'Janvier à mars', href: '/stays?quarter=1', disabled: true }, { label: 'Octobre à décembre', href: '/stays?quarter=4', current: true, count: 3 }] },
  statuses: [], toggles: [], referral: null, categories: [{ value: 'family', label: 'Famille' }, { value: 'wedding', label: 'Mariage' }],
  urls: { new: '/stays/new', recent: '/stays/recents', clear: '/stays', bookings: '/bookings', spaceBookings: '/space_bookings' },
  ...overrides,
})

describe('La liste des séjours', () => {
  it('range par mois, dit ce qui reste dû et ce que contient le séjour', () => {
    renderPage(Index, list())
    expect(screen.getAllByRole('rowheader').map((cell) => cell.textContent)).toEqual(['Octobre 2026', 'Novembre 2026'])
    expect(text()).toContain('Reste 100,00 €')
    expect(screen.getByRole('img', { name: 'Hébergement, Cuisine' })).toBeTruthy()
    expect(screen.queryByRole('link', { name: 'Janvier à mars' })).toBeNull()
  })

  it('pose l’adresse de la fiche sur toute la ligne', () => {
    renderPage(Index, list())
    expect(screen.getByRole('link', { name: 'Client 1' }).closest('tr')?.dataset.stayUrl).toBe('/stays/1')
  })

  it('change la catégorie sur place', async () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    renderPage(Index, list())
    press('Catégorie de Client 3 : Famille. Modifier')
    const field = screen.getByRole('combobox', { name: 'Catégorie de Client 3' })
    await act(async () => { fireEvent.change(field, { target: { value: 'mar' } }) })
    await act(async () => { fireEvent.keyDown(field, { key: 'Enter' }) })
    expect(visit).toHaveBeenCalledWith('/stays/3/update_category', expect.objectContaining({ method: 'patch', data: { from: 'index', stay: { category: 'wedding' } } }))
  })

  it('dit pourquoi la liste est vide', () => {
    renderPage(Index, list({ stays: [], query: 'zorglub', period: null }))
    expect(text()).toContain('Rien ne correspond à cette recherche')
    expect(screen.queryByText('2026')).toBeNull()
  })
})

const decision = {
  stay: { id: 3, name: 'Client 3', email: null, dates: '2 → 4 octobre', status: { kind: 'wait', label: 'En attente' }, totalCents: 40000, dueCents: 40000 } as never,
  urls: { index: '/stays', stay: '/stays/3', submit: '/stays/3/reponse' },
}

describe('Répondre à une demande', () => {
  it('propose un acompte, dit ce qu’il représente et l’envoie', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(PreConfirm, { ...decision, suggestedCents: 20000, ratePercent: 50 })
    fireEvent.change(screen.getByLabelText(/Acompte/), { target: { value: '100,50' } })
    expect(text()).toContain('Soit 25 % du total.')
    press(/Pré-confirmer/)
    expect(post.mock.calls[0].slice(0, 2)).toEqual(['/stays/3/reponse', { deposit_amount: expect.stringMatching(/^100[.,]50?$/) }])
  })

  it('n’envoie ni acompte vide ni refus sans motif', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    const page = renderPage(PreConfirm, { ...decision, suggestedCents: null, ratePercent: 50 })
    press(/Pré-confirmer/)
    expect(text()).toContain('Écris l’acompte à demander')
    page.unmount()

    renderPage(Refuse, { ...decision, reachable: false })
    expect(text()).toContain('Aucun email ne partira')
    press('Refuser la demande')
    expect(text()).toContain('Écris un motif')
    expect(post).not.toHaveBeenCalled()
  })
})

describe('La feuille de bar', () => {
  const sheet: BarSheetProps = {
    stay: { id: 1, name: 'Scouts', dates: '2 → 4 octobre', url: '/stays/1' }, pricedOn: '2 octobre 2026', imposed: false, photos: [],
    items: [
      { id: 7, name: 'Moinette', category: 'Bières', unitCents: 350, quantity: '2', memberPrice: false },
      { id: 8, name: 'Limonade', category: 'Softs', unitCents: 300, quantity: '', memberPrice: true },
      { id: 9, name: 'Mystère', category: 'Softs', unitCents: null, quantity: '', memberPrice: false },
    ],
    urls: { index: '/stays', submit: '/stays/1/bar_sheet', photos: '/photos', catalog: null },
  }

  it('calcule le total pendant la saisie et envoie toute la feuille, même filtrée', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(BarSheet, sheet)
    fireEvent.change(screen.getByLabelText('Quantité de Limonade'), { target: { value: '3' } })
    expect(text()).toContain('Total 16,00 €')
    expect((screen.getByLabelText('Quantité de Mystère') as HTMLInputElement).disabled).toBe(true)

    fireEvent.change(screen.getByLabelText('Chercher un article'), { target: { value: 'moi' } })
    expect(within(screen.getByRole('table')).queryByText('Limonade')).toBeNull()
    press('Enregistrer la feuille')
    expect(patch.mock.calls[0].slice(0, 2)).toEqual(['/stays/1/bar_sheet', { quantities: { 7: '2', 8: '3' } }])
  })
})
