import { router } from '@inertiajs/react'
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import { nextToRead, withEmptied, type ReviewAccount, type ReviewLine } from '../../../components/finance/review/types'
import { renderPage } from '../../../test/render_page'
import Show, { type Props } from './show'

const account = (id: number, code: string, change: Partial<ReviewAccount> = {}): ReviewAccount => ({
  id, code, label: `${code} Compte ${id}`, count: 1, closingCents: 4500, detail: `/detail/${id}`, stamp: 'a', url: `/revue/comptes/${id}`, done: false, freshIds: [], reviewed: null, ...change,
})

const line: ReviewLine = {
  id: 7, entryId: 70, date: '2026-03-01', dateLabel: '1 mars 2026', reference: 'Banque 2026/1', url: '#', label: 'Virement 12', note: null,
  thirdParty: 'Interbio', team: null, debitCents: 4500, creditCents: 0, changeUrl: '/finance/ecritures/lignes/7',
}

const props: Props = {
  guide: null,
  entities: [],
  years: [],
  targets: [{ value: '1', label: '499000 Compte 1' }, { value: '2', label: '601100 Achats buffets' }],
  review: {
    year: { id: 1, label: '2026', entity: 'Fondation', closed: false },
    query: '',
    progress: { done: 0, total: 2 },
    families: [],
    states: [],
    accounts: [account(1, '499000'), account(2, '601100')],
    pending: [{ id: 5, dateLabel: '2 mars 2026', title: 'Colruyt', party: null, account: 'Triodos', remainingCents: -1250, url: '#', form: { entityId: '3', consignorId: '', allocateUrl: '/affecter/5' } }],
    excluded: { count: 0, url: '#' },
    clearUrl: '#',
  },
  refusal: { reason: null, origin: null },
}

beforeEach(() => {
  vi.stubGlobal('fetch', vi.fn(async () => new Response(JSON.stringify({ lines: [line], cancelled: null }), { status: 200, headers: { 'content-type': 'application/json' } })))
  vi.spyOn(router, 'reload').mockImplementation((options) => void options?.onSuccess?.({} as never))
})
afterEach(() => {
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
})

const openFirst = async () => {
  fireEvent.click(screen.getByRole('button', { name: '499000 Compte 1' }))
  return within(await screen.findByRole('table', { name: /Les lignes du 499000/ }))
}

const choose = (field: HTMLElement) => {
  fireEvent.change(field, { target: { value: 'buffets' } })
  fireEvent.keyDown(field, { key: 'Enter' })
  fireEvent.submit(field.closest('form')!)
}

describe('Revue de l’année', () => {
  it('trouve le compte à lire ensuite, et garde celui qu’on vient de vider', () => {
    const [a, b, c] = [account(1, '1'), account(2, '2', { done: true }), account(3, '3')]
    expect(nextToRead([a, b, c], a)?.id).toBe(3)
    expect(nextToRead([a, b, c], c)?.id).toBe(1)
    expect(withEmptied([c], new Map([[1, a]]), new Set([1])).map(({ id, count }) => [id, count])).toEqual([[1, 0], [3, 1]])
  })

  it('change le compte sur la ligne, qui reste à sa place', async () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation((_url, options) => void options?.onSuccess?.({ props: {} } as never))
    renderPage(Show, props)
    const table = await openFirst()
    fireEvent.click(table.getByRole('button', { name: /Changer le compte 499000 : Virement 12/ }))
    choose(table.getByRole('combobox', { name: /Nouveau compte/ }))

    expect(visit.mock.calls[0]).toMatchObject(['/finance/ecritures/lignes/7', { method: 'patch', data: { general_account_id: '2' }, only: ['review'] }])
    await waitFor(() => expect(table.queryByRole('combobox')).toBeNull())
  })

  it('dit pourquoi une ligne ne change pas', async () => {
    renderPage(Show, { ...props, refusal: { reason: 'Mars 2026 est arrêté.', origin: '/piece' } })
    const table = await openFirst()
    fireEvent.click(table.getByRole('button', { name: /Virement 12/ }))
    expect(table.getByText('Mars 2026 est arrêté.')).toBeTruthy()
    expect(table.queryByRole('combobox')).toBeNull()
  })

  it('affecte une ligne en attente en entier', () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => undefined)
    renderPage(Show, props)
    fireEvent.click(screen.getByRole('button', { name: /Choisir le compte : Colruyt/ }))
    choose(screen.getByRole('combobox', { name: /Nouveau compte/ }))
    expect(visit.mock.calls[0]).toMatchObject(['/affecter/5', { method: 'post', data: { cash_allocation: { general_account_id: '2', legal_entity_id: '3', amount: '-12,50' } } }])
  })

  it('« Tout est bon » retient les lignes lues, ferme le compte et ouvre le suivant', async () => {
    const post = vi.spyOn(router, 'post').mockImplementation((_url, _data, options) => void options?.onSuccess?.({ props: {} } as never))
    renderPage(Show, props)
    await openFirst()
    await act(async () => void fireEvent.click(screen.getByRole('button', { name: 'Tout est bon' })))

    expect(post.mock.calls[0].slice(0, 2)).toEqual(['/revue/comptes/1', { line_ids: [7] }])
    expect(screen.getByRole('button', { name: '499000 Compte 1' }).getAttribute('aria-expanded')).toBe('false')
    expect(screen.getByRole('button', { name: '601100 Compte 2' }).getAttribute('aria-expanded')).toBe('true')
  })
})
